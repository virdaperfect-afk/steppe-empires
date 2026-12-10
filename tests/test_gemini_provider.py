from types import SimpleNamespace

import pytest

from app import gemini_provider


def test_generate_text_uses_configured_gemini_model_and_extracts_text(monkeypatch):
    captured = {}

    class FakeResponse:
        def raise_for_status(self):
            return None

        def json(self):
            return {"candidates": [{"content": {"parts": [{"text": "Draft script"}]}}]}

    def fake_post(url, **kwargs):
        captured["url"] = url
        captured.update(kwargs)
        return FakeResponse()

    monkeypatch.setattr(gemini_provider.settings, "gemini_api_key", "test-key")
    monkeypatch.setattr(gemini_provider.settings, "gemini_model", "gemini-test")
    monkeypatch.setattr(gemini_provider.httpx, "post", fake_post)

    assert gemini_provider.generate_text("Write a story", system_instruction="Be safe") == "Draft script"
    assert captured["url"].endswith("/gemini-test:generateContent")
    assert captured["params"] == {"key": "test-key"}
    assert captured["json"]["systemInstruction"]["parts"][0]["text"] == "Be safe"


def test_generate_text_requires_api_key(monkeypatch):
    monkeypatch.setattr(gemini_provider.settings, "gemini_api_key", "")
    with pytest.raises(RuntimeError, match="GEMINI_API_KEY"):
        gemini_provider.generate_text("Write a story")


def test_generate_text_rejects_empty_prompt(monkeypatch):
    monkeypatch.setattr(gemini_provider.settings, "gemini_api_key", "test-key")
    with pytest.raises(ValueError):
        gemini_provider.generate_text(" ")
