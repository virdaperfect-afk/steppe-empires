import pytest

from app.provider_router import ProviderRouter, ProviderRateLimited, ProviderSpec


@pytest.mark.asyncio
async def test_router_falls_back_after_rate_limit(monkeypatch):
    monkeypatch.setenv("A_KEY", "configured")
    monkeypatch.setenv("B_KEY", "configured")
    now = [100.0]
    router = ProviderRouter((
        ProviderSpec("a", frozenset({"video"}), "free", "A_KEY"),
        ProviderSpec("b", frozenset({"video"}), "free", "B_KEY"),
    ), cooldown_seconds=30, clock=lambda: now[0])

    async def limited(**kwargs):
        raise ProviderRateLimited("quota")

    async def good(**kwargs):
        return "clip.mp4"

    result = await router.run("video", {"a": limited, "b": good}, prompt="test")
    assert result["ok"] is True
    assert result["provider"] == "b"
    assert result["fallbacks_used"] == 1
    assert router.status()[0]["cooldown_seconds"] == 30


@pytest.mark.asyncio
async def test_router_does_not_call_unconfigured_or_wrong_capability(monkeypatch):
    monkeypatch.delenv("A_KEY", raising=False)
    router = ProviderRouter((
        ProviderSpec("a", frozenset({"image"}), "free", "A_KEY"),
    ))
    called = False

    async def adapter(**kwargs):
        nonlocal called
        called = True

    result = await router.run("video", {"a": adapter})
    assert result["ok"] is False
    assert called is False
    assert result["reason"] == "no_configured_provider_available"
