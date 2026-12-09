"""Read-only status for configured media generation capabilities."""
from .config import settings


def media_provider_status() -> dict:
    configured = bool(settings.fal_api_key)
    enabled = bool(settings.fal_generation_enabled and configured)
    state = "ready" if enabled else ("missing_api_key" if settings.fal_generation_enabled else "disabled")
    common = {
        "provider": "fal",
        "configured": configured,
        "adapter_implemented": True,
        "ready": enabled,
        "status": state,
    }
    return {
        "video": dict(common),
        "text_to_speech": dict(common),
        "generation_enabled": enabled,
        "billable_jobs_started": False,
        "note": "Status checks do not contact fal or start generation jobs."
    }
