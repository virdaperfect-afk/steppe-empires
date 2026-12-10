import secrets
import hmac
import json
import io
import zipfile
from pathlib import Path
from urllib.parse import quote
from fastapi import FastAPI, HTTPException, Request, UploadFile, File, Header
from fastapi.responses import RedirectResponse, JSONResponse, FileResponse, Response, StreamingResponse
from fastapi.staticfiles import StaticFiles
from itsdangerous import URLSafeTimedSerializer, BadSignature, SignatureExpired
from google_auth_oauthlib.flow import Flow
from mcp.server.fastmcp import FastMCP

from .config import settings
from .database import database_backend
from .security import SCOPES, save_credentials, load_credentials
from .youtube import channel_overview, recent_videos, upload_private, channel_analytics, video_processing_status
from .content import create_content_item, list_content_items, update_content_item
from .production import review_child_script, build_scene_plan, build_production_package
from .providers import media_provider_status
from .renderer import render_slideshow, renderer_capabilities
from .media import register_asset, list_assets, delete_asset
from .object_storage import is_remote, materialize, open_remote, storage_backend
from .fal_provider import provider_status, submit_image, submit_video, submit_narration, get_job_status, download_generated_asset
from .gemini_provider import generate_text

mcp = FastMCP("Virda YouTube Manager", stateless_http=True)
api = FastAPI(title=settings.app_name)


def state_serializer():
    if not settings.oauth_state_secret:
        raise RuntimeError("OAUTH_STATE_SECRET must be configured.")
    return URLSafeTimedSerializer(settings.oauth_state_secret, salt="google-oauth-state")


def valid_bearer(value: str) -> bool:
    expected = settings.mcp_bearer_token
    return bool(expected) and value.startswith("Bearer ") and hmac.compare_digest(value[7:], expected)


@api.get("/api/renderer/capabilities")
def api_renderer_capabilities():
    """Expose safe, read-only FFmpeg capability diagnostics for deployment checks."""
    return renderer_capabilities()


@api.get("/health")
def health():
    return {
        "ok": True, "service": settings.app_name, "mcp": "/mcp",
        "google_oauth_configured": bool(settings.google_client_id and settings.google_client_secret),
        "token_encryption_configured": bool(settings.token_encryption_key),
        "mcp_auth_configured": bool(settings.mcp_bearer_token),
        "database_backend": database_backend(),
        "oauth_token_storage": "postgresql" if settings.database_url else "local_file",
        "media_storage_backend": storage_backend(),
    }


def create_oauth_flow(state=None):
    oauth = Flow.from_client_config(
        {"web": {"client_id": settings.google_client_id,
                 "client_secret": settings.google_client_secret,
                 "auth_uri": "https://accounts.google.com/o/oauth2/auth",
                 "token_uri": "https://oauth2.googleapis.com/token",
                 "redirect_uris": [settings.google_redirect_uri]}},
        scopes=SCOPES, state=state,
    )
    oauth.redirect_uri = settings.google_redirect_uri
    return oauth


@api.get("/oauth/start")
def oauth_start():
    if not settings.google_client_id or not settings.google_client_secret or not settings.oauth_state_secret:
        raise HTTPException(503, "Configure Google OAuth credentials and OAUTH_STATE_SECRET.")
    signed_state = state_serializer().dumps(secrets.token_urlsafe(32))
    oauth = create_oauth_flow(signed_state)
    url, _ = oauth.authorization_url(
        state=signed_state, access_type="offline",
        include_granted_scopes="true", prompt="consent"
    )
    response = RedirectResponse(url)
    response.set_cookie(
        "virda_oauth_state", signed_state, max_age=600, httponly=True,
        secure=settings.google_redirect_uri.startswith("https://"),
        samesite="lax", path="/oauth",
    )
    return response


@api.get("/oauth/callback")
def oauth_callback(request: Request, code: str, state: str):
    cookie_state = request.cookies.get("virda_oauth_state", "")
    if not cookie_state or not hmac.compare_digest(cookie_state, state):
        raise HTTPException(400, "OAuth browser session mismatch. Start the connection again.")
    try:
        state_serializer().loads(state, max_age=600)
    except SignatureExpired:
        raise HTTPException(400, "OAuth state expired. Start the connection again.")
    except BadSignature:
        raise HTTPException(400, "Invalid OAuth state.")
    oauth = create_oauth_flow(state)
    oauth.fetch_token(code=code, state=state)
    save_credentials(oauth.credentials)
    response = JSONResponse({"connected": True, "message": "Google authorization saved securely."})
    response.delete_cookie("virda_oauth_state", path="/oauth")
    return response


@api.post("/media/upload")
async def media_upload(file: UploadFile = File(...), authorization: str = Header(default="")):
    if not valid_bearer(authorization):
        raise HTTPException(401, "Unauthorized")
    if not file.content_type or not file.content_type.startswith("video/"):
        raise HTTPException(415, "Only video files are accepted.")
    upload_dir = Path(settings.upload_dir)
    upload_dir.mkdir(parents=True, exist_ok=True)
    suffix = Path(file.filename or "").suffix.lower()[:12]
    if not suffix or not suffix[1:].isalnum():
        suffix = ".video"
    destination = upload_dir / (secrets.token_urlsafe(24) + suffix)
    total = 0
    try:
        with destination.open("xb") as target:
            while chunk := await file.read(1024 * 1024):
                total += len(chunk)
                if total > settings.max_upload_bytes:
                    raise HTTPException(413, "Video exceeds the configured upload limit.")
                target.write(chunk)
        if total == 0:
            raise HTTPException(400, "Uploaded video is empty.")
    except Exception:
        destination.unlink(missing_ok=True)
        raise
    finally:
        await file.close()
    try:
        asset = register_asset(str(destination), file.filename or destination.name,
                               file.content_type, total)
    except Exception:
        destination.unlink(missing_ok=True)
        raise
    return {"uploaded": True, "file_path": asset["file_path"], "size_bytes": total,
            "note": "Use this server file_path with upload_review_video; upload remains private."}


@mcp.tool()
def create_content_plan(title: str, premise: str = "", target_date: str = "") -> dict:
    """Save a children's channel video idea to the persistent content planner."""
    return create_content_item(title, premise, target_date)


@mcp.tool()
def list_content_plans(status: str = "", limit: int = 30) -> list[dict]:
    """List saved ideas and scripts. Status: idea, script, ready, archived."""
    return list_content_items(status or None, limit)


@mcp.tool()
def update_content_plan(item_id: str, status: str | None = None,
                        script: str | None = None, title: str | None = None,
                        premise: str | None = None, target_date: str | None = None) -> dict:
    """Update an idea or script. Ready status does not publish or upload anything."""
    return update_content_item(item_id, status, script, title, premise, target_date)


@mcp.tool()
def generate_script_draft(item_id: str, extra_instructions: str = "") -> dict:
    """Generate and save a child-friendly script draft with the optional Gemini free-tier API. Does not publish."""
    if len(extra_instructions) > 2000:
        raise ValueError("Extra instructions are too long (maximum 2000 characters).")
    item = next((entry for entry in list_content_items(limit=100) if entry["id"] == item_id), None)
    if item is None:
        return {"generated": False, "reason": "not_found", "item_id": item_id}
    if item.get("status") == "archived":
        return {"generated": False, "reason": "archived_item", "item_id": item_id}
    prompt = (
        "Write a complete, original, age-appropriate children's video script in Russian. "
        "Use a warm, positive tone, clear beginning-middle-ending, simple dialogue, "
        "a constructive learning or kindness theme, and practical scene breaks. "
        "Do not include dangerous imitation, graphic violence, frightening content, "
        "or copyrighted characters. Return only the script.\n\n"
        f"Title: {item['title']}\nPremise: {item.get('premise', '')}\n"
        f"Additional instructions: {extra_instructions or 'None'}"
    )
    try:
        script = generate_text(
            prompt,
            system_instruction="You are a careful children's educational scriptwriter. Create original content and avoid unsafe instructions.",
        )
        saved = update_content_item(item_id, status="script", script=script)
        return {"generated": True, "saved": bool(saved.get("updated")), "item": saved.get("item")}
    except (ValueError, RuntimeError) as exc:
        return {"generated": False, "error": str(exc)}


@mcp.tool()
def review_child_video_script(title: str, script: str) -> dict:
    """Run basic length, tone, and safety-keyword checks on a children's video script."""
    return review_child_script(title, script)


@mcp.tool()
def build_episode_scene_plan(item_id: str, target_duration_seconds: int = 120) -> dict:
    """Turn a saved script into a timed scene plan and production checklist."""
    item = next((entry for entry in list_content_items(limit=100) if entry["id"] == item_id), None)
    if item is None:
        return {"created": False, "reason": "not_found", "item_id": item_id}
    if not item["script"].strip():
        return {"created": False, "reason": "script_missing", "item_id": item_id}
    return build_scene_plan(item["title"], item["script"], target_duration_seconds)


@mcp.tool()
def export_episode_production_package(item_id: str, target_duration_seconds: int = 120) -> dict:
    """Create storyboard prompts, voiceover text, SRT captions and a human review checklist."""
    item = next((entry for entry in list_content_items(limit=100) if entry["id"] == item_id), None)
    if item is None:
        return {"created": False, "reason": "not_found", "item_id": item_id}
    if not item["script"].strip():
        return {"created": False, "reason": "script_missing", "item_id": item_id}
    return build_production_package(item["title"], item["script"], target_duration_seconds)


@mcp.tool()
def get_media_provider_status() -> dict:
    """Report video and voice provider readiness without contacting providers or starting paid jobs."""
    status = media_provider_status()
    status["fal"] = provider_status()
    return status


@mcp.tool()
def generate_mascot_image(prompt: str, aspect_ratio: str = "16:9") -> dict:
    """Submit one paid fal image-generation job. Requires explicit server-side enablement."""
    try:
        return submit_image(prompt, aspect_ratio)
    except (ValueError, RuntimeError) as exc:
        return {"submitted": False, "error": str(exc)}


@mcp.tool()
def generate_cartoon_clip(prompt: str, duration_seconds: int = 8) -> dict:
    """Submit a short paid fal cartoon-video job. Requires explicit server-side enablement."""
    try:
        return submit_video(prompt, duration_seconds)
    except (ValueError, RuntimeError) as exc:
        return {"submitted": False, "error": str(exc)}


@mcp.tool()
def generate_narration(text: str, language_code: str = "ru") -> dict:
    """Submit a paid fal text-to-speech job. Requires explicit server-side enablement."""
    try:
        return submit_narration(text, language_code)
    except (ValueError, RuntimeError) as exc:
        return {"submitted": False, "error": str(exc)}


@mcp.tool()
def get_generation_job_status(status_url: str, response_url: str = "") -> dict:
    """Read the status/result for a previously submitted fal job."""
    try:
        return get_job_status(status_url, response_url)
    except (ValueError, RuntimeError) as exc:
        return {"retrieved": False, "error": str(exc)}


@mcp.tool()
def download_generated_media(url: str) -> dict:
    """Download a generated fal.media image, video or audio file into the app upload directory."""
    try:
        return download_generated_asset(url)
    except (ValueError, RuntimeError) as exc:
        return {"downloaded": False, "error": str(exc)}


@mcp.tool()
def connection_status() -> dict:
    """Check whether Google OAuth credentials are stored and valid."""
    return {"google_connected": load_credentials() is not None}


@mcp.tool()
def get_channel_overview() -> dict:
    """Read the connected YouTube channel overview and statistics."""
    return channel_overview()


@mcp.tool()
def get_recent_videos(max_results: int = 10) -> list[dict]:
    """List recent videos uploaded to the connected channel."""
    return recent_videos(max_results)


@mcp.tool()
def get_video_processing_status(video_id: str) -> dict:
    """Check YouTube upload, privacy, rejection, and processing status for a video."""
    return video_processing_status(video_id)


@mcp.tool()
def get_channel_analytics(days: int = 28) -> dict:
    """Read daily YouTube Analytics for the last 7 to 90 days."""
    return channel_analytics(days)


@mcp.tool()
def upload_review_video(file_path: str, title: str, description: str,
                        tags: list[str] | None = None,
                        made_for_kids: bool = True) -> dict:
    """Upload a server-side media file as PRIVATE for human review; never publishes publicly."""
    with materialize(file_path) as local_file:
        return upload_private(local_file, title, description, tags, made_for_kids)



@api.post("/assets/upload")
async def asset_upload(file: UploadFile = File(...), authorization: str = Header(default="")):
    if not valid_bearer(authorization):
        raise HTTPException(401, "Unauthorized")
    allowed = {
        "image/png": ".png", "image/jpeg": ".jpg", "image/webp": ".webp",
        "audio/mpeg": ".mp3", "audio/wav": ".wav", "audio/x-wav": ".wav",
        "audio/mp4": ".m4a", "audio/aac": ".aac", "audio/ogg": ".ogg",
    }
    suffix = allowed.get(file.content_type or "")
    if not suffix:
        raise HTTPException(415, "Only PNG, JPEG, WebP images and supported audio files are accepted.")
    upload_dir = Path(settings.upload_dir)
    upload_dir.mkdir(parents=True, exist_ok=True)
    destination = upload_dir / (secrets.token_urlsafe(24) + suffix)
    total = 0
    try:
        with destination.open("xb") as target:
            while chunk := await file.read(1024 * 1024):
                total += len(chunk)
                if total > settings.max_upload_bytes:
                    raise HTTPException(413, "Asset exceeds the configured upload limit.")
                target.write(chunk)
        if total == 0:
            raise HTTPException(400, "Uploaded asset is empty.")
    except Exception:
        destination.unlink(missing_ok=True)
        raise
    finally:
        await file.close()
    try:
        asset = register_asset(str(destination), file.filename or destination.name,
                               file.content_type, total)
    except ValueError as exc:
        destination.unlink(missing_ok=True)
        raise HTTPException(400, str(exc))
    return {"uploaded": True, **asset}


@api.get("/api/assets")
def api_list_assets(authorization: str = Header(default="")):
    require_dashboard_auth(authorization)
    return list_assets()

@api.get("/api/assets/download")
def api_download_asset(file_path: str, authorization: str = Header(default="")):
    require_dashboard_auth(authorization)
    assets = {item["file_path"]: item for item in list_assets()}
    asset = assets.get(file_path)
    if asset is None:
        raise HTTPException(404, "Медиафайл не найден в библиотеке.")
    filename = Path(asset["name"]).name
    if is_remote(file_path):
        try:
            body = open_remote(file_path)
        except Exception:
            raise HTTPException(404, "Файл не найден в объектном хранилище.")
        def stream():
            try:
                while chunk := body.read(1024 * 1024):
                    yield chunk
            finally:
                body.close()
        return StreamingResponse(
            stream(), media_type=asset["media_type"],
            headers={"Content-Disposition": f"attachment; filename*=UTF-8''{quote(filename)}"},
        )
    requested = Path(file_path).resolve()
    if not requested.is_file():
        raise HTTPException(404, "Медиафайл не найден в библиотеке.")
    return FileResponse(requested, media_type=asset["media_type"], filename=filename)


@api.delete("/api/assets")
def api_delete_asset(payload: dict, authorization: str = Header(default="")):
    require_dashboard_auth(authorization)
    file_path = payload.get("file_path")
    if not isinstance(file_path, str) or not file_path.strip():
        raise HTTPException(400, "Нужен путь к медиафайлу.")
    try:
        return delete_asset(file_path)
    except ValueError as exc:
        raise HTTPException(400, str(exc))
    except FileNotFoundError as exc:
        raise HTTPException(404, str(exc))


def render_and_register_slideshow(image_paths, durations, audio_path=None, subtitles_srt=None, transition="cut", aspect_ratio="landscape"):
    """Render using local temp copies when sources live in object storage."""
    from contextlib import ExitStack
    with ExitStack() as stack:
        local_images = [stack.enter_context(materialize(path)) for path in image_paths]
        local_audio = stack.enter_context(materialize(audio_path)) if audio_path else None
        result = render_slideshow(local_images, durations, local_audio, subtitles_srt, transition, aspect_ratio)
    output = Path(result["file_path"])
    try:
        asset = register_asset(str(output), output.name, "video/mp4", output.stat().st_size)
        result["asset"] = asset
        result["file_path"] = asset["file_path"]
    except Exception:
        output.unlink(missing_ok=True)
        raise
    return result


@mcp.tool()
def render_episode_slideshow(image_paths: list[str], scene_durations: list[float],
                             audio_path: str = "", subtitles_srt: str = "",
                             transition: str = "cut", aspect_ratio: str = "landscape") -> dict:
    """Render an MP4 slideshow in landscape, portrait or square format."""
    try:
        return render_and_register_slideshow(image_paths, scene_durations, audio_path or None, subtitles_srt or None, transition, aspect_ratio)
    except (ValueError, RuntimeError) as exc:
        return {"rendered": False, "error": str(exc)}



def require_dashboard_auth(authorization: str = Header(default="")):
    if not valid_bearer(authorization):
        raise HTTPException(401, "Нужен действующий ключ доступа.")
    return True


@api.get("/api/dashboard")
def dashboard_data(authorization: str = Header(default="")):
    require_dashboard_auth(authorization)
    plans = list_content_items(limit=100)
    return {
        "service": settings.app_name,
        "google_connected": load_credentials() is not None,
        "generation": provider_status(),
        "media": media_provider_status(),
        "plans": {"total": len(plans),
                  "ideas": sum(x["status"] == "idea" for x in plans),
                  "scripts": sum(x["status"] == "script" for x in plans),
                  "ready": sum(x["status"] == "ready" for x in plans)},
    }


@api.get("/api/content")
def api_list_content(authorization: str = Header(default=""), status: str = ""):
    require_dashboard_auth(authorization)
    try:
        return list_content_items(status or None, 100)
    except ValueError as exc:
        raise HTTPException(400, str(exc))


@api.post("/api/content")
def api_create_content(payload: dict, authorization: str = Header(default="")):
    require_dashboard_auth(authorization)
    try:
        return create_content_item(
            str(payload.get("title", "")),
            str(payload.get("premise", "")),
            str(payload.get("target_date", "")),
        )
    except ValueError as exc:
        raise HTTPException(400, str(exc))


@api.patch("/api/content/{item_id}")
def api_update_content(item_id: str, payload: dict, authorization: str = Header(default="")):
    require_dashboard_auth(authorization)
    allowed = {"status", "script", "title", "premise", "target_date"}
    if not payload or set(payload) - allowed:
        raise HTTPException(400, "Недопустимые поля обновления.")
    try:
        result = update_content_item(item_id, **payload)
        if result.get("updated") is False:
            raise HTTPException(404, "План не найден.")
        return result
    except ValueError as exc:
        raise HTTPException(400, str(exc))



@api.get("/api/publish/status")
def api_publish_status(video_id: str, authorization: str = Header(default="")):
    require_dashboard_auth(authorization)
    try:
        return video_processing_status(video_id)
    except ValueError as exc:
        raise HTTPException(400, str(exc))
    except RuntimeError as exc:
        raise HTTPException(409, str(exc))


@api.post("/api/publish/private")
def api_publish_private(payload: dict, authorization: str = Header(default="")):
    require_dashboard_auth(authorization)
    file_path = payload.get("file_path", "")
    title = payload.get("title", "")
    description = payload.get("description", "")
    tags = payload.get("tags", [])
    made_for_kids = payload.get("made_for_kids", True)
    if not isinstance(file_path, str) or not file_path.strip():
        raise HTTPException(400, "Нужен путь к загруженному видео.")
    if not isinstance(title, str) or not title.strip():
        raise HTTPException(400, "Нужно название видео.")
    if not isinstance(description, str):
        raise HTTPException(400, "Описание должно быть строкой.")
    if not isinstance(tags, list) or any(not isinstance(tag, str) for tag in tags):
        raise HTTPException(400, "tags должен быть списком строк.")
    if not isinstance(made_for_kids, bool):
        raise HTTPException(400, "made_for_kids должен быть логическим значением true или false.")
    try:
        with materialize(file_path) as local_file:
            result = upload_private(local_file, title.strip(), description, tags, made_for_kids)
        return {"uploaded": True, **result}
    except (ValueError, RuntimeError, FileNotFoundError) as exc:
        raise HTTPException(400, str(exc))

@api.get("/api/render/download")
def api_render_download(file_path: str, authorization: str = Header(default="")):
    require_dashboard_auth(authorization)
    if is_remote(file_path):
        asset = next((item for item in list_assets()
                      if item["file_path"] == file_path and item["media_type"] == "video/mp4"), None)
        if asset is None:
            raise HTTPException(404, "Готовый MP4 не найден в медиатеке.")
        return api_download_asset(file_path, authorization)
    upload_root = Path(settings.upload_dir).resolve()
    rendered_root = (upload_root / "rendered").resolve()
    requested = Path(file_path).resolve()
    if not requested.is_relative_to(rendered_root) or requested.suffix.lower() != ".mp4":
        raise HTTPException(400, "Недопустимый путь к готовому MP4.")
    if not requested.is_file():
        raise HTTPException(404, "Готовый MP4 не найден.")
    return FileResponse(requested, media_type="video/mp4", filename="virda-episode.mp4")


@api.post("/api/render/slideshow")
def api_render_slideshow(payload: dict, authorization: str = Header(default="")):
    require_dashboard_auth(authorization)
    image_paths = payload.get("image_paths")
    durations = payload.get("scene_durations")
    audio_path = payload.get("audio_path") or ""
    subtitles_srt = payload.get("subtitles_srt")
    transition = payload.get("transition", "cut")
    aspect_ratio = payload.get("aspect_ratio", "landscape")
    if transition not in {"cut", "fade"}:
        raise HTTPException(400, "transition должен быть cut или fade.")
    if aspect_ratio not in {"landscape", "portrait", "square"}:
        raise HTTPException(400, "aspect_ratio должен быть landscape, portrait или square.")
    if subtitles_srt is not None and not isinstance(subtitles_srt, str):
        raise HTTPException(400, "subtitles_srt должен быть строкой.")
    if not isinstance(image_paths, list) or not isinstance(durations, list):
        raise HTTPException(400, "Нужны списки image_paths и scene_durations.")
    if any(not isinstance(path, str) or not path.strip() for path in image_paths):
        raise HTTPException(400, "Каждый image_paths элемент должен быть непустой строкой.")
    if any(isinstance(value, bool) or not isinstance(value, (int, float)) for value in durations):
        raise HTTPException(400, "Каждая длительность сцены должна быть числом.")
    if audio_path is not None and not isinstance(audio_path, str):
        raise HTTPException(400, "audio_path должен быть строкой или null.")
    try:
        return render_and_register_slideshow(image_paths, durations, audio_path or None, subtitles_srt, transition, aspect_ratio)
    except (ValueError, TypeError) as exc:
        raise HTTPException(400, str(exc))
    except RuntimeError as exc:
        raise HTTPException(503, str(exc))


@api.post("/api/production/package/download")
def api_download_production_package(payload: dict, authorization: str = Header(default="")):
    require_dashboard_auth(authorization)
    item_id = str(payload.get("item_id", ""))
    duration = payload.get("target_duration_seconds", 120)
    item = next((entry for entry in list_content_items(limit=100) if entry["id"] == item_id), None)
    if item is None:
        raise HTTPException(404, "Выпуск не найден.")
    if not item["script"].strip():
        raise HTTPException(400, "Сначала добавь сценарий.")
    try:
        package = build_production_package(item["title"], item["script"], int(duration))
    except (ValueError, TypeError) as exc:
        raise HTTPException(400, str(exc))
    archive = io.BytesIO()
    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED) as bundle:
        bundle.writestr("production-package.json",
                        json.dumps(package, ensure_ascii=False, indent=2))
        bundle.writestr("storyboards.json",
                        json.dumps(package["storyboards"], ensure_ascii=False, indent=2))
        bundle.writestr("subtitles.srt", package["subtitles_srt"])
        bundle.writestr("voiceover.txt", "\n\n".join(
            row["voiceover_text"] for row in package["storyboards"]
        ) + "\n")
        bundle.writestr("production-checklist.txt", "\n".join(
            "- " + entry for entry in package["production_checklist"]
        ) + "\n")
    return Response(
        content=archive.getvalue(),
        media_type="application/zip",
        headers={"Content-Disposition": 'attachment; filename="virda-production-package.zip"'},
    )


@api.post("/api/production/subtitles")
def api_production_subtitles(payload: dict, authorization: str = Header(default="")):
    """Generate timed SRT captions from a saved script without starting paid media jobs."""
    require_dashboard_auth(authorization)
    item_id = str(payload.get("item_id", ""))
    duration = payload.get("target_duration_seconds", 120)
    item = next((entry for entry in list_content_items(limit=100) if entry["id"] == item_id), None)
    if item is None:
        raise HTTPException(404, "Выпуск не найден.")
    if not item["script"].strip():
        raise HTTPException(400, "Сначала добавь сценарий.")
    try:
        package = build_production_package(item["title"], item["script"], int(duration))
    except (ValueError, TypeError) as exc:
        raise HTTPException(400, str(exc))
    return {
        "title": package["title"],
        "target_duration_seconds": int(duration),
        "caption_count": len(package["storyboards"]),
        "subtitles_srt": package["subtitles_srt"],
        "status": "generated",
        "note": "Субтитры рассчитаны по сценам сценария. Проверь синхронизацию с фактической озвучкой перед экспортом.",
    }


@api.post("/api/production/package")
def api_production_package(payload: dict, authorization: str = Header(default="")):
    require_dashboard_auth(authorization)
    item_id = str(payload.get("item_id", ""))
    duration = payload.get("target_duration_seconds", 120)
    item = next((entry for entry in list_content_items(limit=100) if entry["id"] == item_id), None)
    if item is None:
        raise HTTPException(404, "Выпуск не найден.")
    if not item["script"].strip():
        raise HTTPException(400, "Сначала добавь сценарий.")
    try:
        return build_production_package(item["title"], item["script"], int(duration))
    except (ValueError, TypeError) as exc:
        raise HTTPException(400, str(exc))


@api.post("/api/production/review")
def api_review_script(payload: dict, authorization: str = Header(default="")):
    require_dashboard_auth(authorization)
    item_id = str(payload.get("item_id", ""))
    item = next((entry for entry in list_content_items(limit=100) if entry["id"] == item_id), None)
    if item is None:
        raise HTTPException(404, "Выпуск не найден.")
    if not item["script"].strip():
        raise HTTPException(400, "Сначала добавь сценарий.")
    try:
        return review_child_script(item["title"], item["script"])
    except ValueError as exc:
        raise HTTPException(400, str(exc))


@api.post("/api/production/scene-plan")
def api_scene_plan(payload: dict, authorization: str = Header(default="")):
    require_dashboard_auth(authorization)
    item_id = str(payload.get("item_id", ""))
    duration = payload.get("target_duration_seconds", 120)
    item = next((entry for entry in list_content_items(limit=100) if entry["id"] == item_id), None)
    if item is None:
        raise HTTPException(404, "Выпуск не найден.")
    if not item["script"].strip():
        raise HTTPException(400, "Сначала добавь сценарий.")
    try:
        return build_scene_plan(item["title"], item["script"], int(duration))
    except (ValueError, TypeError) as exc:
        raise HTTPException(400, str(exc))


@api.get("/api/channel")
def api_channel(authorization: str = Header(default="")):
    require_dashboard_auth(authorization)
    try:
        return channel_overview()
    except RuntimeError as exc:
        raise HTTPException(409, str(exc))


@api.get("/api/analytics")
def api_analytics(authorization: str = Header(default=""), days: int = 28):
    require_dashboard_auth(authorization)
    try:
        return channel_analytics(days)
    except RuntimeError as exc:
        raise HTTPException(409, str(exc))


class ProtectedMCP:
    """Fail-closed bearer-token gate for the MCP transport."""
    def __init__(self, application):
        self.application = application

    async def __call__(self, scope, receive, send):
        if scope["type"] != "http":
            return await self.application(scope, receive, send)
        headers = dict(scope.get("headers", []))
        supplied = headers.get(b"authorization", b"").decode("latin1")
        if not valid_bearer(supplied):
            body = json.dumps({"error": "Unauthorized"}).encode("utf-8")
            await send({"type": "http.response.start", "status": 401,
                        "headers": [(b"content-type", b"application/json"),
                                    (b"content-length", str(len(body)).encode())]})
            await send({"type": "http.response.body", "body": body})
            return
        await self.application(scope, receive, send)


api.mount("/mcp", ProtectedMCP(mcp.streamable_http_app()))
api.mount("/", StaticFiles(directory=str(Path(__file__).parent / "static"), html=True), name="dashboard")
app = api
