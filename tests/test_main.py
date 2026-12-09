import os
import unittest
from unittest.mock import AsyncMock, patch

os.environ.setdefault("TELEGRAM_BOT_TOKEN", "test-token")
os.environ.setdefault("ADMIN_USER_IDS", "12345")

from app import main


class OfflineFallbackTests(unittest.TestCase):
    def test_coffee_ad_fallback_is_complete(self):
        answer = main.offline_fallback("Составь план рекламного ролика для кофейни на 30 секунд")
        self.assertIn("РЕКЛАМНЫЙ РОЛИК ДЛЯ КОФЕЙНИ", answer)
        self.assertIn("27–30 сек.", answer)
        self.assertIn("РЕЗЕРВНЫЙ РЕЖИМ", answer)

    def test_greeting_fallback_identifies_virda(self):
        answer = main.offline_fallback("Привет, Вирда! Представься")
        self.assertIn("Virda AI Studio", answer)
        self.assertIn("временно ограничивает", answer)

    def test_unknown_task_is_not_misrepresented_as_ai_output(self):
        answer = main.offline_fallback("Напиши сложный анализ рынка")
        self.assertIn("HTTP 429", answer)
        self.assertIn("не буду выдавать", answer)


class AsyncBotTests(unittest.IsolatedAsyncioTestCase):
    async def test_public_customer_access_can_be_enabled(self):
        import httpx as httpx_client
        payload = {
            "update_id": 9201,
            "message": {
                "text": "Хочу заказать рекламный ролик",
                "chat": {"id": 200},
                "from": {"id": 987654},
            },
        }
        main.inflight_updates.clear()
        main.processed_updates.clear()
        with patch.object(main, "ALLOW_ALL_USERS", True), \
             patch.object(main, "WEBHOOK_SECRET", ""), \
             patch.object(main, "process_update", new=AsyncMock()) as process:
            transport = httpx_client.ASGITransport(app=main.app)
            async with httpx_client.AsyncClient(transport=transport, base_url="http://test") as client:
                response = await client.post("/telegram", json=payload)
        self.assertEqual(response.status_code, 200)
        process.assert_awaited_once()
        self.assertEqual(process.await_args.args[2], 987654)

    async def test_openai_is_primary_when_api_key_is_configured(self):
        messages = [{"role": "user", "content": "Привет"}]
        with patch.object(main, "OPENAI_API_KEY", "test-openai-key"), \
             patch.object(main, "ask_openai", new=AsyncMock(return_value="Ответ OpenAI")) as openai:
            answer = await main.ask_model(messages)
        self.assertEqual(answer, "Ответ OpenAI")
        openai.assert_awaited_once_with(messages)

    async def test_cooling_down_model_still_sends_fallback(self):
        sent = []

        async def fake_telegram(method, payload):
            sent.append((method, payload))
            return {}

        with patch.object(main, "telegram", new=AsyncMock(side_effect=fake_telegram)), \
             patch.object(main, "ask_model", new=AsyncMock(
                 side_effect=main.FreeModelsCoolingDown(60)
             )):
            await main.process_message(100, 12345, "Привет, представься")

        self.assertGreaterEqual(len(sent), 2)
        self.assertIn("Приняла задачу", sent[0][1]["text"])
        self.assertIn("Virda AI Studio", sent[-1][1]["text"])

    async def test_status_command_does_not_expose_secrets(self):
        sent = []

        async def fake_telegram(method, payload):
            sent.append(payload["text"])
            return {}

        with patch.object(main, "telegram", new=AsyncMock(side_effect=fake_telegram)):
            await main.process_message(100, 12345, "/status")

        self.assertEqual(len(sent), 1)
        self.assertIn("СТАТУС VIRDA AI STUDIO", sent[0])
        self.assertNotIn("test-token", sent[0])
        self.assertNotIn("Bearer", sent[0])

    async def test_status_excludes_its_own_request_but_keeps_other_work(self):
        sent = []

        async def fake_telegram(method, payload):
            sent.append(payload["text"])
            return {}

        main.inflight_updates.clear()
        main.active_users.clear()
        main.inflight_updates.update({701, 702})
        main.active_users.update({12345, 67890})
        try:
            with patch.object(main, "telegram", new=AsyncMock(side_effect=fake_telegram)):
                await main.process_message(100, 12345, "/status", update_id=701)

            self.assertEqual(len(sent), 1)
            self.assertIn("Другие активные задачи: 1", sent[0])
            self.assertIn("другие пользователи в обработке: 1", sent[0])
        finally:
            main.inflight_updates.clear()
            main.active_users.clear()

    async def test_process_update_retries_before_marking_complete(self):
        main.processed_updates.clear()
        main.processed_update_order.clear()
        main.inflight_updates.clear()
        with patch.object(main, "process_message", new=AsyncMock(
            side_effect=[RuntimeError("temporary Telegram failure"), None]
        )) as process, patch.object(main.asyncio, "sleep", new=AsyncMock()), \
             self.assertLogs(main.log, level="ERROR"):
            main.inflight_updates.add(501)
            await main.process_update(501, 100, 12345, "Привет")
        self.assertEqual(process.await_count, 2)
        self.assertIn(501, main.processed_updates)
        self.assertNotIn(501, main.inflight_updates)

    async def test_failed_update_is_not_marked_processed(self):
        main.processed_updates.clear()
        main.inflight_updates.clear()
        with patch.object(main, "process_message", new=AsyncMock(
            side_effect=RuntimeError("temporary failure")
        )), patch.object(main.asyncio, "sleep", new=AsyncMock()), \
             self.assertLogs(main.log, level="ERROR"):
            main.inflight_updates.add(502)
            with self.assertRaises(RuntimeError):
                await main.process_update(502, 100, 12345, "Привет")
        self.assertNotIn(502, main.processed_updates)
        self.assertNotIn(502, main.inflight_updates)

    async def test_webhook_deduplicates_only_after_success(self):
        import httpx as httpx_client
        main.processed_updates.clear()
        main.processed_update_order.clear()
        main.inflight_updates.clear()
        payload = {
            "update_id": 9001,
            "message": {
                "text": "Привет",
                "chat": {"id": 100},
                "from": {"id": 12345},
            },
        }
        with patch.object(main, "WEBHOOK_SECRET", "test-secret"), \
             patch.object(main, "process_message", new=AsyncMock()) as process:
            transport = httpx_client.ASGITransport(app=main.app)
            async with httpx_client.AsyncClient(transport=transport, base_url="http://test") as client:
                first = await client.post(
                    "/telegram", json=payload,
                    headers={"X-Telegram-Bot-Api-Secret-Token": "test-secret"},
                )
                second = await client.post(
                    "/telegram", json=payload,
                    headers={"X-Telegram-Bot-Api-Secret-Token": "test-secret"},
                )
        self.assertEqual(first.status_code, 200)
        self.assertEqual(second.status_code, 200)
        self.assertEqual(process.await_count, 1)
        self.assertIn(9001, main.processed_updates)

    async def test_webhook_rejects_invalid_secret(self):
        import httpx as httpx_client
        with patch.object(main, "WEBHOOK_SECRET", "test-secret"):
            transport = httpx_client.ASGITransport(app=main.app)
            async with httpx_client.AsyncClient(transport=transport, base_url="http://test") as client:
                response = await client.post("/telegram", json={"update_id": 9100})
        self.assertEqual(response.status_code, 403)

    async def test_webhook_rejects_when_bounded_queue_is_full(self):
        import httpx as httpx_client
        main.inflight_updates.clear()
        main.inflight_updates.add(999)
        payload = {
            "update_id": 9101,
            "message": {
                "text": "Привет",
                "chat": {"id": 100},
                "from": {"id": 12345},
            },
        }
        try:
            with patch.object(main, "WEBHOOK_SECRET", ""), \
                 patch.object(main, "MAX_INFLIGHT_UPDATES", 1):
                transport = httpx_client.ASGITransport(app=main.app)
                async with httpx_client.AsyncClient(transport=transport, base_url="http://test") as client:
                    response = await client.post("/telegram", json=payload)
            self.assertEqual(response.status_code, 503)
            self.assertNotIn(9101, main.inflight_updates)
        finally:
            main.inflight_updates.clear()

    async def test_send_answer_splits_long_messages(self):
        calls = []

        async def fake_telegram(method, payload):
            calls.append(payload["text"])
            return {}

        with patch.object(main, "telegram", new=AsyncMock(side_effect=fake_telegram)):
            await main.send_answer(100, "я" * 8500)

        self.assertEqual(len(calls), 3)
        self.assertTrue(all(len(part) <= 4000 for part in calls))
        self.assertEqual("".join(calls), "я" * 8500)

    async def test_telegram_retries_rate_limit_then_succeeds(self):
        class FakeResponse:
            def __init__(self, status_code, body):
                self.status_code = status_code
                self._body = body

            def json(self):
                return self._body

            def raise_for_status(self):
                if self.status_code >= 400:
                    raise main.httpx.HTTPStatusError(
                        "HTTP error",
                        request=main.httpx.Request("POST", "https://api.telegram.org"),
                        response=main.httpx.Response(self.status_code),
                    )

        class FakeClient:
            def __init__(self):
                self.responses = [
                    FakeResponse(429, {
                        "ok": False,
                        "error_code": 429,
                        "parameters": {"retry_after": 1},
                    }),
                    FakeResponse(200, {"ok": True, "result": {"message_id": 7}}),
                ]

            async def __aenter__(self):
                return self

            async def __aexit__(self, *args):
                return False

            async def post(self, *args, **kwargs):
                return self.responses.pop(0)

        with patch.object(main.httpx, "AsyncClient", return_value=FakeClient()), \
             patch.object(main.asyncio, "sleep", new=AsyncMock()):
            result = await main.telegram("sendMessage", {"chat_id": 1, "text": "test"})

        self.assertEqual(result, {"message_id": 7})


if __name__ == "__main__":
    unittest.main()
