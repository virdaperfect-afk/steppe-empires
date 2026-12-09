import os
import logging
import asyncio
import time
from contextlib import asynccontextmanager

import httpx
from fastapi import FastAPI, Request, HTTPException
from fastapi.responses import JSONResponse

logging.basicConfig(level=os.getenv("LOG_LEVEL", "INFO"))
log = logging.getLogger("virda")

BOT_TOKEN = os.environ["TELEGRAM_BOT_TOKEN"]
ADMIN_IDS = {x.strip() for x in os.getenv("ADMIN_USER_IDS", "").split(",") if x.strip()}
OVH_BASE_URL = os.getenv("OVH_BASE_URL", "https://oai.endpoints.kepler.ai.cloud.ovh.net/v1")
OVH_MODEL = os.getenv("OVH_MODEL", "gpt-oss-20b")
WEBHOOK_SECRET = os.getenv("WEBHOOK_SECRET", "")
SYSTEM_PROMPT = """Ты — Virda, помощник Virda AI Studio. Отвечай на русском языке.
Помогай искать и оценивать заказы, готовить предложения, писать сценарии,
планировать производство коротких видео и проверять качество.
Не утверждай, что отправил сообщения клиентам, выполнил работу или проверил
внешние данные, если этого фактически не произошло. Не принимай за пользователя
заказы, финансовые обязательства и не отправляй сообщения третьим лицам.
Бюджет проекта — строго 0 евро. Не предлагай платные операции без явного согласия.
Не проси пользователя присылать пароли, токены или секретные ключи в чат.
"""

# Lightweight in-memory conversation context. It resets when the free host restarts.
history: dict[int, list[dict[str, str]]] = {}
MAX_TURNS = 8
# OVHcloud anonymous quota: 2 requests/minute/IP/model.
MODEL_MIN_INTERVAL_SECONDS = 35
_model_lock = asyncio.Lock()
_last_model_call = 0.0

async def telegram(method: str, payload: dict):
    async with httpx.AsyncClient(timeout=25) as client:
        response = await client.post(
            f"https://api.telegram.org/bot{BOT_TOKEN}/{method}", json=payload
        )
        response.raise_for_status()
        data = response.json()
        if not data.get("ok"):
            raise RuntimeError(f"Telegram API error: {data}")
        return data.get("result")

async def ask_model(messages: list[dict[str, str]]) -> str:
    # Serialize calls and keep a safety margin under OVHcloud's anonymous quota.
    global _last_model_call
    async with _model_lock:
        wait = MODEL_MIN_INTERVAL_SECONDS - (time.monotonic() - _last_model_call)
        if wait > 0:
            await asyncio.sleep(wait)
        _last_model_call = time.monotonic()
        async with httpx.AsyncClient(timeout=90) as client:
            response = await client.post(
                f"{OVH_BASE_URL.rstrip('/')}/chat/completions",
                headers={"Content-Type": "application/json"},
                json={
                    "model": OVH_MODEL,
                    "messages": messages,
                    "temperature": 0.6,
                    "max_tokens": 900,
                },
            )
            response.raise_for_status()
            body = response.json()
            return body["choices"][0]["message"]["content"].strip()

@asynccontextmanager
async def lifespan(app: FastAPI):
    # A Telegram webhook error must not crash the whole web service.
    public_url = os.getenv("RENDER_EXTERNAL_URL", "").rstrip("/")
    if public_url:
        try:
            await telegram("setWebhook", {
                "url": f"{public_url}/telegram",
                "secret_token": WEBHOOK_SECRET,
                "allowed_updates": ["message"],
                "drop_pending_updates": False,
            })
            log.info("Telegram webhook configured")
        except httpx.HTTPStatusError as exc:
            # Telegram's response body contains the useful reason (e.g. invalid token/URL).
            # Do not log request headers or the bot token.
            log.error(
                "Telegram setWebhook failed: HTTP %s; response: %s",
                exc.response.status_code,
                exc.response.text[:1000],
            )
        except Exception:
            log.exception("Telegram setWebhook failed unexpectedly; web service will stay online")
    else:
        log.warning("RENDER_EXTERNAL_URL is missing; Telegram webhook was not configured")
    yield

app = FastAPI(title="Virda AI Studio Bot", lifespan=lifespan)

@app.get("/")
async def health():
    return {"ok": True, "service": "Virda AI Studio Bot"}

@app.post("/telegram")
async def telegram_webhook(request: Request):
    if WEBHOOK_SECRET:
        received = request.headers.get("X-Telegram-Bot-Api-Secret-Token", "")
        if received != WEBHOOK_SECRET:
            raise HTTPException(status_code=403, detail="Invalid webhook secret")

    update = await request.json()
    message = update.get("message") or {}
    chat = message.get("chat") or {}
    user = message.get("from") or {}
    text = (message.get("text") or "").strip()
    chat_id = chat.get("id")
    user_id = user.get("id")

    if not chat_id or not user_id or not text:
        return JSONResponse({"ok": True})

    # Closed by default: only the configured owner can use this private assistant.
    if not ADMIN_IDS or str(user_id) not in ADMIN_IDS:
        await telegram("sendMessage", {
            "chat_id": chat_id,
            "text": "Этот бот пока доступен только владельцу. Попроси администратора добавить твой Telegram ID."
        })
        return {"ok": True}

    if text in ("/start", "/help"):
        await telegram("sendMessage", {
            "chat_id": chat_id,
            "text": (
                "Привет! Я Virda AI Studio. Напиши задачу обычным сообщением.\n\n"
                "Команды:\n/start — начало\n/help — помощь\n/reset — очистить контекст\n\n"
                "Сейчас это тестовая версия: память временная, а бесплатная модель "
                "имеет ограничения по частоте запросов."
            )
        })
        return {"ok": True}

    if text == "/reset":
        history.pop(user_id, None)
        await telegram("sendMessage", {"chat_id": chat_id, "text": "Контекст диалога очищен."})
        return {"ok": True}

    messages = [{"role": "system", "content": SYSTEM_PROMPT}]
    messages.extend(history.get(user_id, []))
    messages.append({"role": "user", "content": text})

    try:
        answer = await ask_model(messages)
    except httpx.HTTPStatusError as exc:
        status = exc.response.status_code
        detail = exc.response.text[:600]
        log.warning("Model provider returned HTTP %s: %s", status, detail)
        if status == 429:
            reset = exc.response.headers.get("ratelimit-reset") or exc.response.headers.get("x-ratelimit-reset")
            wait_text = f" Примерно через {reset} секунд попробуй снова." if reset and reset.isdigit() else " Подожди около минуты и попробуй снова."
            answer = "OVHcloud временно ограничил бесплатные запросы (HTTP 429): лимит общий для IP-адреса и модели." + wait_text
        elif status in (401, 403):
            answer = "Сервис ИИ отклонил доступ (HTTP %s). Проверь настройки доступа провайдера." % status
        elif status == 404:
            answer = "Сервис ИИ не нашёл модель или адрес API (HTTP 404). Настройки модели исправлены; если ошибка останется, проверим логи."
        elif status == 413:
            answer = "Запрос слишком большой для сервиса ИИ (HTTP 413). Сократи сообщение и попробуй снова."
        else:
            answer = "Сервис ИИ вернул ошибку HTTP %s. Подробность записана в лог Render." % status
    except Exception:
        log.exception("Model request failed")
        answer = "Не удалось связаться с ИИ-моделью. Попробуй позже."

    previous = history.get(user_id, [])
    history[user_id] = (previous + [
        {"role": "user", "content": text},
        {"role": "assistant", "content": answer},
    ])[-MAX_TURNS * 2:]

    # Telegram message limit is 4096 characters.
    for offset in range(0, len(answer), 4000):
        await telegram("sendMessage", {"chat_id": chat_id, "text": answer[offset:offset+4000]})
    return {"ok": True}
