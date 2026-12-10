"""Guarded fal.ai queue adapter. Generation is disabled until explicitly enabled by an operator."""
from urllib.parse import urlparse
import httpx
from .config import settings

BASE_URL = "https://queue.fal.run"


def _credentials():
    if not settings.fal_api_key:
        raise RuntimeError("FAL_API_KEY is not configured.")


def _enabled():
    if not settings.fal_generation_enabled:
        raise RuntimeError("Generation is disabled. Set FAL_GENERATION_ENABLED=true after reviewing provider costs.")
    _credentials()


def _endpoint(value: str) -> str:
    value = (value or "").strip().strip("/")
    parts = value.split("/")
    if not value or len(parts) < 2 or any(not p or p in {".", ".."} for p in parts):
        raise ValueError("Invalid fal model endpoint.")
    if any(not (p.replace("-", "").replace("_", "").isalnum()) for p in parts):
        raise ValueError("Invalid fal model endpoint.")
    return value


def _safe_queue_url(value: str) -> str:
    try:
        parsed = urlparse(value or "")
        port = parsed.port
    except ValueError as exc:
        raise ValueError("Provider returned an unsafe queue URL.") from exc
    if (
        parsed.scheme != "https"
        or parsed.hostname != "queue.fal.run"
        or parsed.username
        or parsed.password
        or port not in (None, 443)
        or parsed.fragment
    ):
        raise ValueError("Provider returned an unsafe queue URL.")
    return value


def provider_status() -> dict:
    configured = bool(settings.fal_api_key)
    enabled = bool(settings.fal_generation_enabled)
    return {
        "provider": "fal",
        "configured": configured,
        "generation_enabled": enabled and configured,
        "status": "ready" if enabled and configured else ("disabled" if not enabled else "missing_api_key"),
        "billable_jobs_started": False,
        "models": {
            "image": settings.fal_image_endpoint,
            "video": settings.fal_video_endpoint,
            "text_to_speech": settings.fal_tts_endpoint,
        },
        "note": "Status check does not contact fal or start jobs."
    }


def _submit(endpoint: str, payload: dict) -> dict:
    _enabled()
    endpoint = _endpoint(endpoint)
    url = f"{BASE_URL}/{endpoint}"
    try:
        response = httpx.post(
            url, json=payload,
            headers={"Authorization": f"Key {settings.fal_api_key}", "Content-Type": "application/json"},
            timeout=30.0,
        )
        response.raise_for_status()
        data = response.json()
    except httpx.HTTPStatusError as exc:
        raise RuntimeError(f"fal rejected the generation request (HTTP {exc.response.status_code}).") from exc
    except (httpx.HTTPError, ValueError) as exc:
        raise RuntimeError("fal generation request failed or returned invalid JSON.") from exc
    if not isinstance(data, dict) or not data.get("request_id") or not data.get("status_url") or not data.get("response_url"):
        raise RuntimeError("fal response did not contain the expected queue handles.")
    status_url = _safe_queue_url(data["status_url"])
    response_url = _safe_queue_url(data["response_url"])
    cancel_url = _safe_queue_url(data["cancel_url"]) if data.get("cancel_url") else ""
    return {
        "submitted": True, "provider": "fal", "endpoint_id": endpoint,
        "request_id": data["request_id"], "status_url": status_url,
        "response_url": response_url, "cancel_url": cancel_url,
        "queue_position": data.get("queue_position"),
        "note": "Generation job submitted. It may incur provider charges."
    }


def submit_image(prompt: str, aspect_ratio: str = "16:9") -> dict:
    prompt = (prompt or "").strip()
    if not 3 <= len(prompt) <= 50000:
        raise ValueError("Image prompt must contain 3 to 50000 characters.")
    if aspect_ratio not in {"16:9", "1:1", "9:16", "4:3", "3:2"}:
        raise ValueError("Unsupported image aspect ratio.")
    return _submit(settings.fal_image_endpoint, {
        "prompt": prompt, "aspect_ratio": aspect_ratio, "num_images": 1,
        "output_format": "png", "safety_tolerance": "2"
    })


def submit_video(prompt: str, duration_seconds: int = 8) -> dict:
    prompt = (prompt or "").strip()
    if not 3 <= len(prompt) <= 25000:
        raise ValueError("Video prompt must contain 3 to 25000 characters.")
    if not 2 <= int(duration_seconds) <= 45:
        raise ValueError("Video duration must be between 2 and 45 seconds for the configured model.")
    return _submit(settings.fal_video_endpoint, {
        "prompt": prompt, "duration": int(duration_seconds),
        "resolution": "720p", "aspect_ratio": "16:9",
        "audio": False, "enable_safety_checker": True
    })


def submit_narration(text: str, language_code: str = "ru") -> dict:
    text = (text or "").strip()
    if not 1 <= len(text) <= 5000:
        raise ValueError("Narration text must contain 1 to 5000 characters.")
    if language_code not in {"ru", "en"}:
        raise ValueError("Supported narration languages are ru and en.")
    return _submit(settings.fal_tts_endpoint, {
        "text": text, "language_code": language_code,
        "output_format": "mp3_44100_128", "enable_safety_checker": True
    })


def get_job_status(status_url: str, response_url: str = "") -> dict:
    _credentials()
    status_url = _safe_queue_url(status_url)
    headers = {"Authorization": f"Key {settings.fal_api_key}"}
    try:
        response = httpx.get(status_url, headers=headers, timeout=20.0)
        response.raise_for_status()
        status = response.json()
        result = None
        if isinstance(status, dict) and status.get("status") == "COMPLETED" and response_url:
            response_url = _safe_queue_url(response_url)
            result_response = httpx.get(response_url, headers=headers, timeout=60.0)
            result_response.raise_for_status()
            result = result_response.json()
    except httpx.HTTPError as exc:
        raise RuntimeError("Could not retrieve fal job status.") from exc
    return {"provider": "fal", "status": status, "result": result}


def download_generated_asset(url: str) -> dict:
    """Download a generated file from fal's media CDN into the protected upload directory."""
    from pathlib import Path
    import secrets
    from .config import settings

    try:
        parsed = urlparse(url or "")
        host = (parsed.hostname or "").lower()
        port = parsed.port
    except ValueError as exc:
        raise ValueError("Only HTTPS files hosted on fal.media are accepted.") from exc
    if (
        parsed.scheme != "https"
        or not (host == "fal.media" or host.endswith(".fal.media"))
        or parsed.username
        or parsed.password
        or port not in (None, 443)
        or parsed.fragment
    ):
        raise ValueError("Only HTTPS files hosted on fal.media are accepted.")
    allowed_types = {
        "image/png": ".png", "image/jpeg": ".jpg", "image/webp": ".webp",
        "video/mp4": ".mp4", "audio/mpeg": ".mp3", "audio/wav": ".wav",
        "audio/mp4": ".m4a", "audio/aac": ".aac", "audio/ogg": ".ogg",
    }
    upload_dir = Path(settings.upload_dir)
    upload_dir.mkdir(parents=True, exist_ok=True)
    destination = None
    total = 0
    try:
        with httpx.stream("GET", url, timeout=60.0, follow_redirects=False) as response:
            response.raise_for_status()
            media_type = response.headers.get("content-type", "").split(";")[0].lower()
            suffix = allowed_types.get(media_type)
            if not suffix:
                raise ValueError("fal file type is not an allowed image, video or audio format.")
            length = response.headers.get("content-length")
            if length and int(length) > settings.max_upload_bytes:
                raise ValueError("Generated asset exceeds the configured upload limit.")
            destination = upload_dir / (secrets.token_urlsafe(24) + suffix)
            with destination.open("xb") as target:
                for chunk in response.iter_bytes(1024 * 1024):
                    total += len(chunk)
                    if total > settings.max_upload_bytes:
                        raise ValueError("Generated asset exceeds the configured upload limit.")
                    target.write(chunk)
        if total == 0:
            raise ValueError("Generated asset is empty.")
        # Keep generated files visible in the same persistent library as user uploads.
        from .media import register_asset
        asset = register_asset(
            str(destination), f"fal-generated-{destination.name}", media_type, total
        )
        return {"downloaded": True, **asset}
    except Exception:
        if destination:
            destination.unlink(missing_ok=True)
        raise
