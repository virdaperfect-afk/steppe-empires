# Virda YouTube Manager v0.3

FastAPI + MCP Streamable HTTP starter for managing one YouTube channel.

## Included
- Health endpoint at `/health`.
- Google OAuth start/callback with signed, expiring state bound to an HttpOnly browser cookie.
- Google OAuth tokens encrypted at rest using Fernet.
- MCP tools: `connection_status`, `get_channel_overview`, `get_recent_videos`, `get_video_processing_status`, `get_channel_analytics`, `upload_review_video`, `create_content_plan`, `list_content_plans`, `update_content_plan`, `review_child_video_script`, `build_episode_scene_plan`, `export_episode_production_package`, `get_media_provider_status`, `render_episode_slideshow`.
- Persistent SQLite content planner: ideas, scripts, target dates, and workflow statuses (`idea`, `script`, `ready`, `archived`). Marking an item ready never publishes it.\n- Script review flags length and selected potentially sensitive terms; it is a helper, not a child-safety certification.\n- Scene-plan tool splits a saved script into timed narration blocks and a production checklist; it does not render video or audio.\n- Production package tool exports storyboard prompts, voiceover text, SRT subtitles, and a human review checklist. It prepares assets for an external generator/editor but does not generate media.\n- Media provider status tool reports whether video/TTS adapters are implemented and configured. Provider checks never contact external services or start billable jobs; no generation adapter is enabled yet.
- Protected MCP transport using a required Bearer token.
- Authenticated remote video upload endpoint at `POST /media/upload`; accepts video MIME types only, streams in bounded chunks, enforces the configured size limit, and stores files under the configured upload directory.\n- Authenticated asset upload endpoint at `POST /assets/upload` for PNG/JPEG/WebP still images and supported audio formats.\n- Local FFmpeg renderer creates a 720p MP4 slideshow from 2–30 uploaded still images, optional narration/music audio, and per-scene durations. It does not create original artwork or synthesize narration.
- Uploaded file response includes a server-side `file_path` that can be passed to `upload_review_video`.
- YouTube uploads are hard-coded to **private** for human review; no public publishing tool exists.
- Made-for-kids classification is explicit and defaults to true. Verify the correct audience classification for each video.

## Local setup
1. Enable YouTube Data API v3 and YouTube Analytics API in Google Cloud.
2. Create OAuth Client ID (Web application), add redirect URI `http://localhost:8000/oauth/callback`.
3. Copy `.env.example` to `.env`; fill Google client credentials.
4. Generate a Fernet key, OAuth state secret, and MCP bearer token (commands below).
5. Install Python 3.12+, run `pip install -r requirements.txt`.
6. Run `uvicorn app.server:app --reload --port 8000`.
7. Open `http://localhost:8000/oauth/start` and approve on Google's own page.
8. MCP endpoint: `http://localhost:8000/mcp`.
9. Upload media with multipart form field `file` to `/media/upload`, using `Authorization: Bearer <MCP_BEARER_TOKEN>`. Then pass the returned `file_path` to `upload_review_video`.

Generate secrets:
```bash
python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"
python -c "import secrets; print(secrets.token_urlsafe(48))"
```
Run the second command separately for `OAUTH_STATE_SECRET` and `MCP_BEARER_TOKEN`.

## Render deployment
The included `render.yaml` defines a persistent disk for encrypted tokens and uploaded media. Set all `sync: false` environment variables in Render. Set `GOOGLE_REDIRECT_URI` to the exact public callback URL and add that same URL to Google Cloud OAuth client configuration. The MCP and media upload routes both fail closed unless `MCP_BEARER_TOKEN` is set.

## Safety and remaining work
This is an early working foundation, not a production-ready public service. The MCP endpoint uses a static Bearer token; confirm that the target ChatGPT connector supports this authentication method before connecting. If it requires OAuth-based MCP authorization, implement that provider instead of weakening the gate. Keep secrets in the host's secret manager and protect backups.

AI video-generation adapters, AI narration/TTS, advanced editing/timeline UI, scheduling, analytics reporting, approval dashboard, Android client, and background job runner are not implemented yet. Local slideshow rendering is available when FFmpeg is installed. YouTube upload remains private; public publishing must be a separate explicit approval step.

A remote MCP server does not automatically connect to ChatGPT. It needs HTTPS deployment and an explicit connection through a supported ChatGPT app/connector configuration. Availability depends on plan and workspace settings.

Never send Google passwords or 2FA codes in chat. Authorize only on Google's official consent page.
