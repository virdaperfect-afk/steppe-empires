"""Capability-aware provider failover primitives for Virda Film Studio.

Adapters are injected by the application; this module never invents credentials
or silently purchases credits. Cooldowns are process-local until a durable job
store is configured.
"""
from __future__ import annotations

import os
import time
from dataclasses import dataclass
from typing import Any, Awaitable, Callable


class ProviderUnavailable(RuntimeError):
    """Provider is offline, unconfigured, or temporarily unavailable."""


class ProviderRateLimited(ProviderUnavailable):
    """Provider returned a quota/rate-limit response."""


@dataclass(frozen=True)
class ProviderSpec:
    name: str
    capabilities: frozenset[str]
    tier: str
    env_key: str | None = None


DEFAULT_PROVIDERS = (
    ProviderSpec("comfyui", frozenset({"image", "video", "upscale"}), "local", "COMFYUI_URL"),
    ProviderSpec("huggingface", frozenset({"image", "text"}), "free-limited", "HF_TOKEN"),
    ProviderSpec("gemini", frozenset({"text", "storyboard"}), "free-limited", "GEMINI_API_KEY"),
    ProviderSpec("groq", frozenset({"text", "script"}), "free-limited", "GROQ_API_KEY"),
    ProviderSpec("fal", frozenset({"image", "video", "tts"}), "paid-or-trial", "FAL_API_KEY"),
)


class ProviderRouter:
    """Try eligible providers in configured order and cool down quota failures."""

    def __init__(self, providers=DEFAULT_PROVIDERS, cooldown_seconds: int = 900,
                 clock: Callable[[], float] = time.monotonic):
        self.providers = tuple(providers)
        self.cooldown_seconds = max(1, int(cooldown_seconds))
        self.clock = clock
        self._cooldowns: dict[str, float] = {}

    def status(self) -> list[dict[str, Any]]:
        now = self.clock()
        return [{
            "name": item.name,
            "tier": item.tier,
            "capabilities": sorted(item.capabilities),
            "configured": bool(os.getenv(item.env_key)) if item.env_key else True,
            "cooldown_seconds": max(0, int(self._cooldowns.get(item.name, 0) - now)),
        } for item in self.providers]

    async def run(self, capability: str, adapters: dict[str, Callable[..., Awaitable[Any]]],
                  **payload: Any) -> dict[str, Any]:
        now = self.clock()
        candidates = [
            item for item in self.providers
            if capability in item.capabilities
            and item.name in adapters
            and (not item.env_key or bool(os.getenv(item.env_key)))
            and self._cooldowns.get(item.name, 0) <= now
        ]
        failures = []
        for provider in candidates:
            try:
                result = await adapters[provider.name](**payload)
                self._cooldowns.pop(provider.name, None)
                return {"ok": True, "provider": provider.name, "result": result,
                        "fallbacks_used": len(failures)}
            except ProviderRateLimited as exc:
                self._cooldowns[provider.name] = self.clock() + self.cooldown_seconds
                failures.append({"provider": provider.name, "reason": "rate_limited",
                                 "detail": str(exc)[:300]})
            except ProviderUnavailable as exc:
                failures.append({"provider": provider.name, "reason": "unavailable",
                                 "detail": str(exc)[:300]})
        return {"ok": False, "provider": None, "result": None,
                "fallbacks_used": len(failures), "failures": failures,
                "reason": "no_configured_provider_available" if not candidates and not failures
                          else "all_candidates_failed"}
