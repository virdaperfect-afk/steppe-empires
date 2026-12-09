"""Safe provider registry for optional media-generation integrations.

No network calls or billable jobs are started by this module. A real adapter must
be implemented and explicitly enabled before media can be generated.
"""
from .config import settings


SUPPORTED_VIDEO_ADAPTERS = {"none"}
SUPPORTED_TTS_ADAPTERS = {"none"}


def media_provider_status() -> dict:
    video_name = (settings.video_provider or "none").strip().lower()
    tts_name = (settings.tts_provider or "none").strip().lower()
    video_supported = video_name in SUPPORTED_VIDEO_ADAPTERS
    tts_supported = tts_name in SUPPORTED_TTS_ADAPTERS
    return {
        "video": {
            "provider": video_name,
            "configured": video_name != "none" and bool(settings.video_api_key),
            "adapter_implemented": video_supported,
            "ready": False,
            "status": "disabled" if video_name == "none" else (
                "adapter_not_implemented" if not video_supported else "not_ready"
            ),
        },
        "text_to_speech": {
            "provider": tts_name,
            "configured": tts_name != "none" and bool(settings.tts_api_key),
            "adapter_implemented": tts_supported,
            "ready": False,
            "status": "disabled" if tts_name == "none" else (
                "adapter_not_implemented" if not tts_supported else "not_ready"
            ),
        },
        "generation_enabled": False,
        "billable_jobs_started": False,
        "note": (
            "Provider credentials alone do not enable generation. A reviewed adapter "
            "and an explicit generation workflow are required; this status check never "
            "contacts a provider or spends credits."
        ),
    }
