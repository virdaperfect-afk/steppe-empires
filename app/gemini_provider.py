"""Optional Google Gemini text generation using the AI Studio Developer API."""
import httpx

from .config import settings

API_ROOT = "https://generativelanguage.googleapis.com/v1beta/models"


def generate_text(prompt: str, *, system_instruction: str = "") -> str:
    api_key = settings.gemini_api_key.strip()
    if not api_key:
        raise RuntimeError("Gemini is not configured. Add GEMINI_API_KEY in the service environment.")
    prompt = (prompt or "").strip()
    if not prompt or len(prompt) > 20000:
        raise ValueError("Prompt must contain 1 to 20000 characters.")
    model = settings.gemini_model.strip() or "gemini-2.5-flash-lite"
    payload = {
        "systemInstruction": {"parts": [{"text": system_instruction}]} if system_instruction else None,
        "contents": [{"role": "user", "parts": [{"text": prompt}]}],
        "generationConfig": {"temperature": 0.7, "maxOutputTokens": 8192},
    }
    if payload["systemInstruction"] is None:
        del payload["systemInstruction"]
    try:
        response = httpx.post(
            f"{API_ROOT}/{model}:generateContent",
            params={"key": api_key},
            json=payload,
            timeout=90.0,
        )
        response.raise_for_status()
        data = response.json()
    except httpx.TimeoutException as exc:
        raise RuntimeError("Gemini request timed out. Try again later.") from exc
    except httpx.HTTPStatusError as exc:
        # Never include response body or request URL: provider errors may echo sensitive details.
        raise RuntimeError(f"Gemini API returned HTTP {exc.response.status_code}. Check the model and API quota.") from exc
    except httpx.HTTPError as exc:
        raise RuntimeError("Could not reach the Gemini API.") from exc
    parts = (
        data.get("candidates", [{}])[0]
        .get("content", {})
        .get("parts", [])
    )
    text = "\n".join(part.get("text", "") for part in parts if isinstance(part, dict)).strip()
    if not text:
        raise RuntimeError("Gemini returned no text. The request may have been blocked or truncated.")
    return text
