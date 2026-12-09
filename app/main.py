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
ALLOW_ALL_USERS = os.getenv("ALLOW_ALL_USERS", "false").strip().lower() in {"1", "true", "yes", "on"}
OVH_BASE_URL = os.getenv("OVH_BASE_URL", "https://oai.endpoints.kepler.ai.cloud.ovh.net/v1")
OVH_MODEL = os.getenv("OVH_MODEL", "Olala-v1.0-mini-7A1B")
# All entries below are listed as Free in OVHcloud's official AI Endpoints catalogue.
# The primary model is tried first; the other free text models are fallbacks.
OVH_FREE_MODELS = [
    x.strip() for x in os.getenv(
        "OVH_FREE_MODELS",
        "Olala-v1.0-mini-7A1B,Olala-v1.0-summarise"
    ).split(",")
    if x.strip() and "translate" not in x.strip().lower()
]
if OVH_MODEL not in OVH_FREE_MODELS:
    OVH_FREE_MODELS.insert(0, OVH_MODEL)
OVH_API_KEY = os.getenv("OVH_API_KEY", "").strip()
OPENAI_API_KEY = os.getenv("OPENAI_API_KEY", "").strip()
OPENAI_MODEL = os.getenv("OPENAI_MODEL", "gpt-5.4-mini").strip()
OPENAI_BASE_URL = os.getenv("OPENAI_BASE_URL", "https://api.openai.com/v1").rstrip("/")
WEBHOOK_SECRET = os.getenv("WEBHOOK_SECRET", "")
SYSTEM_PROMPT = """Ты — Virda, помощник Virda AI Studio. Отвечай на русском языке.
Ты — цифровой консультант Virda AI Studio. Помогай клиентам вежливо и по делу:
выясняй задачу, уточняй требования, предлагай следующий шаг и помогай подготовить
бриф на рекламный ролик, видео, дизайн, контент или цифровой продукт.
Не выдумывай прайс, скидки, сроки, гарантии, портфолио, наличие свободных специалистов
или условия договора. Если точные сведения не переданы, честно скажи, что уточнишь
их у команды, и попроси только необходимую информацию для предварительного брифа.
Не заявляй, что заказ оформлен, оплата получена, клиенту перезвонили или работа выполнена,
если это фактически не подтверждено. Не принимай платежи и не заключай договоры.
Не проси присылать пароли, токены, платёжные данные или секретные ключи.
"""

history: dict[int, list[dict[str, str]]] = {}
MAX_TURNS = 8
MODEL_MIN_INTERVAL_SECONDS = 65 if not OVH_API_KEY else 1
MODEL_TIMEOUT = httpx.Timeout(connect=15, read=90, write=20, pool=15)
_model_lock = asyncio.Lock()
_model_next_allowed: dict[str, float] = {}
_model_unavailable_until: dict[str, float] = {}


class FreeModelsCoolingDown(Exception):
    def __init__(self, retry_seconds: int):
        self.retry_seconds = max(1, retry_seconds)
        super().__init__(f"All free models are rate-limited; retry in {self.retry_seconds}s")
_user_locks: dict[int, asyncio.Lock] = {}
processed_updates: set[int] = set()
processed_update_order: deque[int] = deque(maxlen=5000)
inflight_updates: set[int] = set()
pending_answers: dict[int, str] = {}
MAX_INFLIGHT_UPDATES = 100
active_users: set[int] = set()
webhook_configured = False


def user_lock(user_id: int) -> asyncio.Lock:
    lock = _user_locks.get(user_id)
    if lock is None:
        lock = asyncio.Lock()
        _user_locks[user_id] = lock
    return lock


async def telegram(method: str, payload: dict):
    """Call Telegram with bounded retries for rate limits and transient server errors."""
    last_error = None
    async with httpx.AsyncClient(timeout=25) as client:
        for attempt in range(4):
            try:
                response = await client.post(
                    f"https://api.telegram.org/bot{BOT_TOKEN}/{method}", json=payload
                )
                try:
                    data = response.json()
                except ValueError:
                    data = {}

                error_code = data.get("error_code", response.status_code)
                if response.status_code == 429 or error_code == 429:
                    retry_after = (data.get("parameters") or {}).get("retry_after")
                    try:
                        delay = max(1, min(60, int(retry_after)))
                    except (TypeError, ValueError):
                        delay = min(2 ** attempt, 8)
                    log.warning("Telegram rate limit on %s; retrying in %ss", method, delay)
                    if attempt < 3:
                        await asyncio.sleep(delay)
                        continue

                if response.status_code >= 500 and attempt < 3:
                    delay = min(2 ** attempt, 8)
                    log.warning("Telegram server error on %s; retrying in %ss", method, delay)
                    await asyncio.sleep(delay)
                    continue

                response.raise_for_status()
                if not data.get("ok"):
                    raise RuntimeError(
                        f"Telegram API error {error_code}: {data.get('description', 'unknown error')}"
                    )
                return data.get("result")
            except httpx.RequestError as exc:
                last_error = exc
                if attempt >= 3:
                    raise
                delay = min(2 ** attempt, 8)
                log.warning("Telegram connection failed on %s (%s); retrying in %ss",
                            method, type(exc).__name__, delay)
                await asyncio.sleep(delay)

    if last_error:
        raise last_error
    raise RuntimeError(f"Telegram request {method} failed after retries")


async def ask_openai(messages: list[dict[str, str]]) -> str:
    """Use the official OpenAI API when a project API key is configured."""
    async with httpx.AsyncClient(timeout=MODEL_TIMEOUT) as client:
        response = await client.post(
            f"{OPENAI_BASE_URL}/chat/completions",
            headers={
                "Content-Type": "application/json",
                "Authorization": f"Bearer {OPENAI_API_KEY}",
            },
            json={
                "model": OPENAI_MODEL,
                "messages": messages,
                "max_completion_tokens": 900,
                "store": False,
            },
        )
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
        raise ValueError("OpenAI returned an empty answer")
    log.info("AI response generated successfully (provider=OpenAI, model=%s)", OPENAI_MODEL)
    return answer


async def ask_model(messages: list[dict[str, str]]) -> str:
    # Prefer OpenAI when its project API key is configured; otherwise keep OVH as fallback.
    if OPENAI_API_KEY:
        return await ask_openai(messages)
    if not OVH_FREE_MODELS:
        raise RuntimeError("No free OVH models configured")

    now = time.monotonic()
    candidates = []
    earliest_retry = None

    # Select a free model whose anonymous per-model quota is not cooling down.
    for model in OVH_FREE_MODELS:
        unavailable = _model_unavailable_until.get(model, 0.0)
        next_allowed = max(unavailable, _model_next_allowed.get(model, 0.0))
        if next_allowed > now:
            remaining = int(next_allowed - now) + 1
            earliest_retry = remaining if earliest_retry is None else min(earliest_retry, remaining)
            continue
        candidates.append(model)

    if not candidates:
        raise FreeModelsCoolingDown(earliest_retry or MODEL_MIN_INTERVAL_SECONDS)

    async with _model_lock:
        # Re-check after acquiring the lock: another user's request may have used a model.
        for model in candidates:
            now = time.monotonic()
            next_allowed = max(
                _model_unavailable_until.get(model, 0.0),
                _model_next_allowed.get(model, 0.0),
            )
            if next_allowed > now:
                remaining = int(next_allowed - now) + 1
                earliest_retry = remaining if earliest_retry is None else min(earliest_retry, remaining)
                continue

            _model_next_allowed[model] = now + MODEL_MIN_INTERVAL_SECONDS
            try:
                async with httpx.AsyncClient(timeout=MODEL_TIMEOUT) as client:
                    response = await client.post(
                        f"{OVH_BASE_URL.rstrip('/')}/chat/completions",
                        headers={
                            "Content-Type": "application/json",
                            **({"Authorization": f"Bearer {OVH_API_KEY}"} if OVH_API_KEY else {}),
                        },
                        json={
                            "model": model,
                            "messages": messages,
                            "temperature": 0.6,
                            "max_tokens": 900,
                        },
                    )

                if response.status_code == 429:
                    retry_after = response.headers.get("Retry-After", "")
                    try:
                        delay = max(MODEL_MIN_INTERVAL_SECONDS, min(300, int(float(retry_after))))
                    except (TypeError, ValueError):
                        delay = MODEL_MIN_INTERVAL_SECONDS
                    _model_next_allowed[model] = time.monotonic() + delay
                    log.warning("Free model %s rate-limited; cooling down %ss and trying another free model", model, delay)
                    remaining = delay
                    earliest_retry = remaining if earliest_retry is None else min(earliest_retry, remaining)
                    continue

                if response.status_code == 404:
                    _model_unavailable_until[model] = time.monotonic() + 3600
                    log.warning("Free model %s is unavailable (404); skipping for one hour", model)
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
                    log.warning("Free model %s returned an empty answer; trying next free model", model)
                    continue

                log.info("AI response generated successfully (free model=%s)", model)
                return answer

            except httpx.TimeoutException as exc:
                _model_next_allowed[model] = time.monotonic() + 30
                log.warning("Free model %s timed out (%s); trying next free model", model, type(exc).__name__)
                continue
            except httpx.HTTPStatusError as exc:
                status = exc.response.status_code
                log.warning("Free model %s returned HTTP %s: %s", model, status, exc.response.text[:300])
                if status in (401, 403):
                    _model_unavailable_until[model] = time.monotonic() + 3600
                    log.error("Free model %s rejected access (HTTP %s); skipping for one hour", model, status)
                    continue
                _model_next_allowed[model] = time.monotonic() + 30
                continue
            except httpx.RequestError as exc:
                _model_next_allowed[model] = time.monotonic() + 30
                log.warning("Free model %s connection failed (%s); trying next free model", model, type(exc).__name__)
                continue

    if earliest_retry is None:
        earliest_retry = MODEL_MIN_INTERVAL_SECONDS
    raise FreeModelsCoolingDown(earliest_retry)


async def send_answer(chat_id: int, answer: str):
    for offset in range(0, len(answer), 4000):
        await telegram("sendMessage", {
            "chat_id": chat_id,
            "text": answer[offset:offset + 4000],
        })


def offline_fallback(user_text: str) -> str:
    """Useful zero-cost responses for common tasks when every hosted model is rate-limited."""
    text = user_text.lower()
    if any(word in text for word in ("кофейн", "кофе", "coffee")) and any(
        word in text for word in ("ролик", "реклам", "видео", "30 секунд", "30 сек")
    ):
        return (
            "РЕЗЕРВНЫЙ РЕЖИМ — бесплатные AI-модели временно ограничили запросы. "
            "Ниже готовый базовый сценарий, чтобы не оставлять тебя без результата.\n\n"
            "РЕКЛАМНЫЙ РОЛИК ДЛЯ КОФЕЙНИ — 30 СЕКУНД\n"
            "0–4 сек. Крупный план: свежемолотые кофейные зёрна, бариста готовит эспрессо. "
            "Звук кофемолки и льющейся воды.\n"
            "4–9 сек. Молоко вливается в чашку, появляется рисунок латте-арт. "
            "Текст на экране: «Твой любимый момент начинается здесь».\n"
            "9–15 сек. Гость берёт чашку, улыбается; уютный интерьер и друзья за столиком. "
            "Закадровый голос: «Загляни на чашечку кофе и небольшую паузу среди дел».\n"
            "15–22 сек. Показать 2–3 напитка и десерт крупным планом. "
            "Текст: «Кофе • десерты • уютная атмосфера».\n"
            "22–27 сек. Бариста подаёт фирменный напиток. Голос: «Выбирай свой вкус — "
            "мы уже готовим».\n"
            "27–30 сек. Логотип, адрес и соцсети кофейни. Голос: «Ждём тебя сегодня!» "
            "Финальный экран: «Забегай в [название кофейни]».\n\n"
            "СЪЁМКА И МОНТАЖ: вертикально 9:16, тёплый естественный свет, "
            "короткие склейки по 1–2 секунды, спокойная бодрая музыка без нарушения авторских прав. "
            "Перед публикацией замени текст в квадратных скобках и добавь реальные адрес и контакты."
        )
    if any(word in text for word in ("привет", "здравств", "представься", "кто ты")):
        return (
            "Привет! Я Virda AI Studio — твой цифровой помощник. "
            "Могу помогать с идеями, текстами, сценариями видео, планами проектов, "
            "анализом и программированием. Сейчас внешний бесплатный AI-сервис "
            "временно ограничивает запросы, поэтому сложные ответы могут быть недоступны."
        )
    return (
        "Сейчас бесплатный AI-провайдер OVHcloud ограничил запросы (HTTP 429), "
        "и все настроенные бесплатные модели недоступны. Я не буду выдавать "
        "заготовку за ответ ИИ или заставлять тебя ждать несколько минут. "
        "Попробуй повторить задачу позже; платные запросы не выполняются."
    )


def remember_processed_update(update_id: int | None):
    if update_id is None or update_id in processed_updates:
        return
    if len(processed_update_order) == processed_update_order.maxlen:
        processed_updates.discard(processed_update_order[0])
    processed_update_order.append(update_id)
    processed_updates.add(update_id)


async def process_update(update_id: int | None, chat_id: int, user_id: int, user_text: str):
    """Retry transient processing/delivery failures; deduplicate only after success."""
    try:
        for attempt in range(4):
            try:
                await process_message(chat_id, user_id, user_text, update_id=update_id)
                remember_processed_update(update_id)
                return
            except Exception:
                log.exception("Update processing failed (attempt %s/4)", attempt + 1)
                if attempt == 3:
                    raise
                await asyncio.sleep(min(2 ** attempt, 8))
    finally:
        if update_id is not None:
            inflight_updates.discard(update_id)


async def process_unauthorized_update(update_id: int | None, chat_id: int):
    try:
        for attempt in range(4):
            try:
                await telegram("sendMessage", {
                    "chat_id": chat_id,
                    "text": "Этот бот пока доступен только владельцу. Попроси администратора добавить твой Telegram ID.",
                })
                remember_processed_update(update_id)
                return
            except Exception:
                log.exception("Unauthorized-user notice failed (attempt %s/4)", attempt + 1)
                if attempt == 3:
                    raise
                await asyncio.sleep(min(2 ** attempt, 8))
    finally:
        if update_id is not None:
            inflight_updates.discard(update_id)


async def process_message(chat_id: int, user_id: int, user_text: str, update_id: int | None = None):
    active_users.add(user_id)
    try:
        await _process_message_locked(chat_id, user_id, user_text, update_id=update_id)
    finally:
        active_users.discard(user_id)


def status_text(current_user_id: int | None = None, current_update_id: int | None = None) -> str:
    """Expose operational status, excluding the /status request itself from activity counts."""
    now = time.monotonic()
    other_updates = len(inflight_updates) - int(
        current_update_id is not None and current_update_id in inflight_updates
    )
    other_users = len(active_users) - int(
        current_user_id is not None and current_user_id in active_users
    )
    lines = [
        "СТАТУС VIRDA AI STUDIO",
        f"Telegram webhook: {'подтверждён' if webhook_configured else 'не подтверждён'}.",
        f"Другие активные задачи: {max(0, other_updates)}; другие пользователи в обработке: {max(0, other_users)}.",
        "История диалога: только в памяти; после перезапуска не сохраняется.",
        f"AI-провайдер: OpenAI ({OPENAI_MODEL})." if OPENAI_API_KEY else
        f"AI-провайдер: OVHcloud; моделей чата: {len(OVH_FREE_MODELS)}.",
        "Авторизация OpenAI: API-ключ настроен." if OPENAI_API_KEY else
        ("Авторизация OVHcloud: API-ключ настроен." if OVH_API_KEY else
        "Авторизация OVHcloud: без API-ключа; действует анонимный лимит провайдера."),
    ]
    for model in OVH_FREE_MODELS:
        until = max(
            _model_unavailable_until.get(model, 0.0),
            _model_next_allowed.get(model, 0.0),
        )
        remaining = max(0, int(until - now + 0.999))
        state = f"локальная пауза {remaining} сек." if remaining else "локальная пауза не активна"
        lines.append(f"• {model}: {state}")
    lines.append("Фактическая доступность моделей проверяется при отправке задачи.")
    lines.append("Платные запросы автоматически не включаются.")
    return "\n".join(lines)


async def _process_message_locked(chat_id: int, user_id: int, user_text: str, update_id: int | None = None):
    # Serialize messages from the same user so history remains in the right order.
    async with user_lock(user_id):
        if user_text in ("/start", "/help"):
            await telegram("sendMessage", {
                "chat_id": chat_id,
                "text": (
                    "Привет! Я Virda AI Studio. Напиши задачу обычным сообщением.\n\n"
                    "Команды:\n/start — начало\n/help — помощь\n/status — состояние сервиса\n/reset — очистить контекст\n\n"
                    "Если бесплатные модели временно недоступны, использую безопасный резервный ответ."
                ),
            })
            return

        if user_text == "/status":
            await telegram("sendMessage", {
                "chat_id": chat_id,
                "text": status_text(current_user_id=user_id, current_update_id=update_id),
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

        # Reuse a generated answer if Telegram delivery failed on an earlier retry.
        answer = pending_answers.get(update_id) if update_id is not None else None
        if answer is None:
            messages = [{"role": "system", "content": SYSTEM_PROMPT}]
            messages.extend(history.get(user_id, []))
            messages.append({"role": "user", "content": user_text})

            try:
                answer = await ask_model(messages)
            except FreeModelsCoolingDown as exc:
                log.warning("All free chat models are rate-limited; using local fallback (retry_after=%ss)", exc.retry_seconds)
                answer = offline_fallback(user_text)
            except httpx.TimeoutException as exc:
                log.warning("AI provider timed out (%s); using local fallback", type(exc).__name__)
                answer = offline_fallback(user_text)
            except httpx.HTTPStatusError as exc:
                status = exc.response.status_code
                log.warning("AI provider returned HTTP %s: %s", status, exc.response.text[:400])
                answer = offline_fallback(user_text)
            except (httpx.RequestError, ValueError, KeyError) as exc:
                log.exception("AI request failed (%s); using local fallback", type(exc).__name__)
                answer = offline_fallback(user_text)
            except Exception:
                log.exception("Unexpected AI processing failure; using local fallback")
                answer = offline_fallback(user_text)

            if update_id is not None:
                pending_answers[update_id] = answer

        # Do not mark the update complete or mutate history until Telegram confirms delivery.
        await send_answer(chat_id, answer)

        previous = history.get(user_id, [])
        history[user_id] = (previous + [
            {"role": "user", "content": user_text},
            {"role": "assistant", "content": answer},
        ])[-MAX_TURNS * 2:]
        if update_id is not None:
            pending_answers.pop(update_id, None)


@asynccontextmanager
async def lifespan(app: FastAPI):
    global webhook_configured
    webhook_configured = False
    public_url = os.getenv("RENDER_EXTERNAL_URL", "").rstrip("/")
    log.info("Startup config: admin_allowlist_entries=%d, ovh_api_key_configured=%s, webhook_secret_configured=%s, free_models=%s", len(ADMIN_IDS), bool(OVH_API_KEY), bool(WEBHOOK_SECRET), OVH_FREE_MODELS)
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
            webhook_configured = True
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
        "models": OVH_FREE_MODELS,
        "telegram_webhook_configured": webhook_configured,
        "admin_allowlist_configured": bool(ADMIN_IDS),
        "provider": "openai" if OPENAI_API_KEY else "ovhcloud",
        "model": OPENAI_MODEL if OPENAI_API_KEY else OVH_MODEL,
        "provider_auth_configured": bool(OPENAI_API_KEY or OVH_API_KEY),
    }


@app.post("/telegram")
async def telegram_webhook(request: Request, background_tasks: BackgroundTasks):
    if WEBHOOK_SECRET:
        received = request.headers.get("X-Telegram-Bot-Api-Secret-Token", "")
        if received != WEBHOOK_SECRET:
            raise HTTPException(status_code=403, detail="Invalid webhook secret")

    update = await request.json()
    update_id = update.get("update_id")
    if update_id is not None and (update_id in processed_updates or update_id in inflight_updates):
        return {"ok": True}

    message = update.get("message") or {}
    chat = message.get("chat") or {}
    user = message.get("from") or {}
    user_text = (message.get("text") or "").strip()
    chat_id = chat.get("id")
    user_id = user.get("id")

    if not chat_id or not user_id or not user_text:
        remember_processed_update(update_id)
        return JSONResponse({"ok": True})

    # Do not acknowledge new work when the in-memory queue is saturated.
    # Telegram will retry a 503 delivery; the cap protects a small free instance.
    if len(inflight_updates) >= MAX_INFLIGHT_UPDATES:
        raise HTTPException(status_code=503, detail="Virda queue is temporarily full")

    if update_id is not None:
        inflight_updates.add(update_id)

    is_admin = bool(ADMIN_IDS) and str(user_id) in ADMIN_IDS
    if not is_admin and not ALLOW_ALL_USERS:
        background_tasks.add_task(process_unauthorized_update, update_id, chat_id)
        return {"ok": True}

    # Acknowledge Telegram only after the update has been accepted into the bounded queue.
    background_tasks.add_task(process_update, update_id, chat_id, user_id, user_text)
    return {"ok": True}
