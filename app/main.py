import os
import logging
import asyncio
import time
from collections import deque
from contextlib import asynccontextmanager

import httpx
from fastapi import BackgroundTasks, FastAPI, Request, HTTPException
from fastapi.responses import JSONResponse

logging.basicConfig(level=os.getenv("LOG_LEVEL", "INFO"))
# httpx logs full request URLs at INFO; Telegram Bot API URLs contain the bot token.
logging.getLogger("httpx").setLevel(logging.WARNING)
logging.getLogger("httpcore").setLevel(logging.WARNING)
log = logging.getLogger("virda")

BOT_TOKEN = os.environ["TELEGRAM_BOT_TOKEN"]
ADMIN_IDS = {x.strip() for x in os.getenv("ADMIN_USER_IDS", "").split(",") if x.strip()}
OVH_BASE_URL = os.getenv("OVH_BASE_URL", "https://oai.endpoints.kepler.ai.cloud.ovh.net/v1")
OVH_MODEL = os.getenv("OVH_MODEL", "Olala-v1.0-mini-7A1B")
OVH_API_KEY = os.getenv("OVH_API_KEY", "").strip()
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

history: dict[int, list[dict[str, str]]] = {}
MAX_TURNS = 8
MODEL_MIN_INTERVAL_SECONDS = 65 if not OVH_API_KEY else 1
MODEL_TIMEOUT = httpx.Timeout(connect=20, read=240, write=30, pool=20)
_model_lock = asyncio.Lock()
_last_model_call = 0.0
_user_locks: dict[int, asyncio.Lock] = {}
processed_updates: set[int] = set()
processed_update_order: deque[int] = deque(maxlen=5000)
active_users: set[int] = set()


def user_lock(user_id: int) -> asyncio.Lock:
    lock = _user_locks.get(user_id)
    if lock is None:
        lock = asyncio.Lock()
        _user_locks[user_id] = lock
    return lock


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
    global _last_model_call
    async with _model_lock:
        wait = MODEL_MIN_INTERVAL_SECONDS - (time.monotonic() - _last_model_call)
        if wait > 0:
            log.info("Provider rate-limit pacing: waiting %.1fs", wait)
            await asyncio.sleep(wait)

        for attempt in range(2):
            _last_model_call = time.monotonic()
            async with httpx.AsyncClient(timeout=MODEL_TIMEOUT) as client:
                response = await client.post(
                    f"{OVH_BASE_URL.rstrip('/')}/chat/completions",
                    headers={
                        "Content-Type": "application/json",
                        **({"Authorization": f"Bearer {OVH_API_KEY}"} if OVH_API_KEY else {}),
                    },
                    json={
                        "model": OVH_MODEL,
                        "messages": messages,
                        "temperature": 0.6,
                        "max_tokens": 900,
                    },
                )

            if response.status_code == 429 and attempt == 0:
                retry_after = response.headers.get("Retry-After", "")
                try:
                    delay = max(65 if not OVH_API_KEY else 15, min(180, int(float(retry_after))))
                except (TypeError, ValueError):
                    delay = 65 if not OVH_API_KEY else 30
                log.warning("AI provider returned HTTP 429; one retry in %ss", delay)
                await asyncio.sleep(delay)
                continue

            response.raise_for_status()
            body = response.json()
            answer = body["choices"][0]["message"]["content"]
            if isinstance(answer, list):
                answer = "".join(
                    part.get("text", "") if isinstance(part, dict) else str(part)
                    for part in answer
                )
            answer = str(answer or "").strip()
            if not answer:
                raise RuntimeError("AI provider returned an empty answer")
            log.info("AI response generated successfully (model=%s)", OVH_MODEL)
            return answer

    raise RuntimeError("AI provider rate limit remained active after retry")


async def send_answer(chat_id: int, answer: str):
    for offset in range(0, len(answer), 4000):
        await telegram("sendMessage", {
            "chat_id": chat_id,
            "text": answer[offset:offset + 4000],
        })


async def process_message(chat_id: int, user_id: int, user_text: str):
    try:
        await _process_message_locked(chat_id, user_id, user_text)
    finally:
        active_users.discard(user_id)


async def _process_message_locked(chat_id: int, user_id: int, user_text: str):
    # Serialize messages from the same user so history remains in the right order.
    async with user_lock(user_id):
        if user_text in ("/start", "/help"):
            await telegram("sendMessage", {
                "chat_id": chat_id,
                "text": (
                    "Привет! Я Virda AI Studio. Напиши задачу обычным сообщением.\n\n"
                    "Команды:\n/start — начало\n/help — помощь\n/reset — очистить контекст\n\n"
                    "Работаю через бесплатную модель; скорость ответа зависит от её доступности."
                ),
            })
            return

        if user_text == "/reset":
            history.pop(user_id, None)
            await telegram("sendMessage", {
                "chat_id": chat_id,
                "text": "Контекст диалога очищен.",
            })
            return

        await telegram("sendMessage", {
            "chat_id": chat_id,
            "text": "Приняла задачу. Готовлю ответ…",
        })

        messages = [{"role": "system", "content": SYSTEM_PROMPT}]
        messages.extend(history.get(user_id, []))
        messages.append({"role": "user", "content": user_text})

        try:
            answer = await ask_model(messages)
        except httpx.TimeoutException as exc:
            log.warning("AI provider timed out (%s)", type(exc).__name__)
            answer = (
                "Модель не успела ответить за 4 минуты. Это задержка на стороне "
                "поставщика ИИ, а не ошибка Telegram. Попробуй отправить задачу ещё раз "
                "чуть позже. Я не буду запускать повторные платные запросы."
            )
        except httpx.HTTPStatusError as exc:
            status = exc.response.status_code
            # Keep provider response snippets in logs only; never expose keys or raw payloads.
            log.warning("AI provider returned HTTP %s: %s", status, exc.response.text[:400])
            if status == 429:
                answer = (
                    "Бесплатный AI-сервис временно ограничил запросы (HTTP 429). "
                    "Повторная попытка уже выполнена. Дождись восстановления лимита и отправь задачу снова."
                )
            elif status in (401, 403):
                answer = "AI-сервис отклонил доступ (HTTP %s). Проверь авторизацию и доступность модели." % status
            elif status == 404:
                answer = "AI-модель или адрес API не найдены (HTTP 404). Проверь настройки модели."
            else:
                answer = "AI-сервис вернул ошибку HTTP %s. Подробности записаны в лог Render." % status
        except (httpx.RequestError, ValueError, KeyError) as exc:
            log.exception("AI request failed (%s)", type(exc).__name__)
            answer = "Не удалось связаться с AI-сервисом. Подробности записаны в лог Render."
        except Exception:
            log.exception("Unexpected AI processing failure")
            answer = "Произошла внутренняя ошибка Virda. Подробности записаны в лог Render."

        previous = history.get(user_id, [])
        history[user_id] = (previous + [
            {"role": "user", "content": user_text},
            {"role": "assistant", "content": answer},
        ])[-MAX_TURNS * 2:]

        try:
            await send_answer(chat_id, answer)
        except Exception:
            log.exception("Failed to deliver AI answer to Telegram chat")


@asynccontextmanager
async def lifespan(app: FastAPI):
    public_url = os.getenv("RENDER_EXTERNAL_URL", "").rstrip("/")
    log.info("Startup config: admin_allowlist_entries=%d, ovh_api_key_configured=%s, webhook_secret_configured=%s, model=%s", len(ADMIN_IDS), bool(OVH_API_KEY), bool(WEBHOOK_SECRET), OVH_MODEL)
    if not ADMIN_IDS:
        log.error("ADMIN_USER_IDS is empty: incoming Telegram messages will be rejected")
    if not OVH_API_KEY:
        log.warning("OVH_API_KEY is not configured: anonymous free-tier quota applies")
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
            log.error(
                "Telegram setWebhook failed: HTTP %s; response: %s",
                exc.response.status_code,
                exc.response.text[:1000],
            )
        except Exception:
            log.exception("Telegram setWebhook failed; web service will stay online")
    else:
        log.warning("RENDER_EXTERNAL_URL is missing; Telegram webhook was not configured")
    yield


app = FastAPI(title="Virda AI Studio Bot", lifespan=lifespan)


@app.get("/")
@app.head("/")
async def health():
    return {
        "ok": True,
        "service": "Virda AI Studio Bot",
        "model": OVH_MODEL,
        "telegram_webhook_configured": bool(os.getenv("RENDER_EXTERNAL_URL")),
        "admin_allowlist_configured": bool(ADMIN_IDS),
        "provider_auth_configured": bool(OVH_API_KEY),
    }


@app.post("/telegram")
async def telegram_webhook(request: Request, background_tasks: BackgroundTasks):
    if WEBHOOK_SECRET:
        received = request.headers.get("X-Telegram-Bot-Api-Secret-Token", "")
        if received != WEBHOOK_SECRET:
            raise HTTPException(status_code=403, detail="Invalid webhook secret")

    update = await request.json()
    update_id = update.get("update_id")
    if update_id is not None:
        if update_id in processed_updates:
            return {"ok": True}
        if len(processed_update_order) == processed_update_order.maxlen:
            processed_updates.discard(processed_update_order[0])
        processed_update_order.append(update_id)
        processed_updates.add(update_id)

    message = update.get("message") or {}
    chat = message.get("chat") or {}
    user = message.get("from") or {}
    user_text = (message.get("text") or "").strip()
    chat_id = chat.get("id")
    user_id = user.get("id")

    if not chat_id or not user_id or not user_text:
        return JSONResponse({"ok": True})

    if not ADMIN_IDS or str(user_id) not in ADMIN_IDS:
        background_tasks.add_task(
            telegram,
            "sendMessage",
            {
                "chat_id": chat_id,
                "text": "Этот бот пока доступен только владельцу. Попроси администратора добавить твой Telegram ID.",
            },
        )
        return {"ok": True}

    # Acknowledge Telegram immediately; avoid stacking requests against the free model.
    if user_id in active_users:
        background_tasks.add_task(
            telegram, "sendMessage",
            {"chat_id": chat_id, "text": "Я уже обрабатываю твоё предыдущее сообщение. Дождись ответа, затем отправляй следующее."}
        )
        return {"ok": True}
    active_users.add(user_id)
    background_tasks.add_task(process_message, chat_id, user_id, user_text)
    return {"ok": True}
