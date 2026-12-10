# Virda YouTube Manager v0.4

FastAPI + MCP Streamable HTTP service for planning and managing a children's YouTube channel.

## Working features

- Health endpoint: `/health`.
- Google OAuth start/callback with signed, expiring state bound to an HttpOnly browser cookie.
- Google OAuth tokens encrypted at rest using Fernet.
- Protected MCP transport using a required static Bearer token.
- YouTube channel overview, recent videos, Analytics and upload-processing status.
- Private-only YouTube upload for human review; no public publishing tool exists.
- Content planner: ideas, scripts, target dates and statuses (`idea`, `script`, `ready`, `archived`). Uses SQLite locally by default or managed PostgreSQL when `DATABASE_URL` is configured. Marking an item ready never publishes it. PostgreSQL also stores the encrypted Google OAuth token, so that token survives Render restarts when the database is configured.
- Basic child-script review and scene planning. This is a keyword/length helper, not child-safety certification.
- Production package export: storyboard prompts, voiceover text, SRT subtitles and human review checklist.
- Authenticated uploads: `POST /media/upload` for video and `POST /assets/upload` for PNG/JPEG/WebP images and supported audio.
- Local FFmpeg renderer: `render_episode_slideshow` creates 1280x720 MP4 from 2–30 supplied still images and optional supplied audio.
- Guarded fal.ai queue adapter for mascot images, short cartoon clips and Russian/English narration. It is disabled by default; generation tools cannot submit paid jobs until `FAL_GENERATION_ENABLED=true` and `FAL_API_KEY` are configured. Generated media hosted on fal.media can be safely downloaded into local uploads for subsequent FFmpeg rendering or private YouTube review upload.
- fal job status/result retrieval validates returned queue URLs against the official `queue.fal.run` host before sending credentials.

## MCP tools

`connection_status`, `get_channel_overview`, `get_recent_videos`, `get_video_processing_status`, `get_channel_analytics`, `upload_review_video`, `create_content_plan`, `list_content_plans`, `update_content_plan`, `review_child_video_script`, `build_episode_scene_plan`, `export_episode_production_package`, `get_media_provider_status`, `render_episode_slideshow`, `generate_mascot_image`, `generate_cartoon_clip`, `generate_narration`, `get_generation_job_status`, `download_generated_media`.

## Local setup

1. Enable YouTube Data API v3 and YouTube Analytics API in Google Cloud.
2. Create a Google OAuth Web Client and add the exact callback URI.
3. Copy `.env.example` to `.env`; fill Google credentials and generate secrets.
4. Install Python 3.12+, then run `pip install -r requirements.txt`.
5. Run `uvicorn app.server:app --reload --port 8000`.
6. Open `/oauth/start` and authorize on Google's official consent page.
7. MCP endpoint: `/mcp`.

Generate secrets:
```bash
python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"
python -c "import secrets; print(secrets.token_urlsafe(48))"
```
Run the second command separately for `OAUTH_STATE_SECRET` and `MCP_BEARER_TOKEN`.

## Media generation

The fal adapter uses these configured model defaults:
- Images: `google/nano-banana-3`.
- Short clips: `alibaba/happy-wan/text-to-video`, limited by this adapter to 2–45 seconds, 720p, silent (the model also supports 480p/1080p, but the adapter currently fixes 720p).
- Narration: `elevenlabs/tts/eleven-v4`, Russian or English.

Set `FAL_API_KEY` in the deployment secret manager. Keep `FAL_GENERATION_ENABLED=false` until the account owner reviews current provider prices and intentionally enables generation. Each call to a generation MCP tool can incur a charge. Status checks do not contact fal or spend credits. Job submission returns queue handles; use `get_generation_job_status` to retrieve completion and output metadata. Generated files can be downloaded from the fal.media CDN into local storage. Multi-scene AI clip assembly and automatic soundtrack synchronization remain future work.

## Render deployment and durable database

The Render Free filesystem is ephemeral. Set `DATABASE_URL` to a managed PostgreSQL connection string to persist the content planner, media index and encrypted Google OAuth token outside Render. Without it, the app uses local SQLite and an encrypted token file, both of which can disappear after a restart, spin-down or deploy. The app creates its three required tables automatically on first connection. Set `DATABASE_URL` in Render's environment settings and keep `TOKEN_ENCRYPTION_KEY` unchanged: changing that key makes previously stored Google credentials unreadable.

A Supabase Free PostgreSQL project is one possible $0 starting point: currently 500 MB per project, but projects with too little database activity for a week can pause. Pausing retains data, but the app will be unavailable until the project is resumed. Render also warns that unusually high outbound traffic to external databases can suspend Free web services. Keep usage modest and monitor both providers. This configuration persists database records and OAuth credentials. To persist uploaded originals and rendered MP4s as well, configure Cloudflare R2 using `OBJECT_STORAGE_ENDPOINT_URL`, `OBJECT_STORAGE_BUCKET`, `OBJECT_STORAGE_ACCESS_KEY_ID` and `OBJECT_STORAGE_SECRET_ACCESS_KEY`. The app stores only object identifiers and metadata in PostgreSQL, streams downloads from R2, and materializes temporary local copies only while FFmpeg or YouTube upload tools need a local file. If R2 is not configured, media remains on the ephemeral local filesystem.

Cloudflare R2 currently includes 10 GB-month Standard storage, 1 million Class A requests and 10 million Class B requests monthly, with no egress fees; usage beyond free allowances can cost money. Render Free may suspend services that initiate unusually high external traffic, so monitor usage and avoid heavy repeated media transfers. The service is configured to auto-deploy commits to `main`; the operator must configure `DATABASE_URL`, R2 credentials, all existing OAuth/MCP secrets and the exact public OAuth callback URI in Render.

## Important limitations / remaining production work

This is a functioning development foundation, not a fully launched channel-management product. Remaining work includes:
- Real credentials and OAuth consent for the intended YouTube channel.
- HTTPS hosting and a confirmed ChatGPT MCP connection method; the current transport uses static Bearer auth and may not match every connector's authentication requirements.
- Actual generated-media download, asset persistence, multi-scene video assembly and final preview workflow.
- A human approval dashboard, scheduling, retry/background job worker and robust analytics reports.
- Configure `DATABASE_URL` with a managed PostgreSQL database before relying on planner records or Google OAuth across Render restarts. Free database tiers can pause and may not include backups.
- Configure R2 credentials in Render to activate durable media storage; without them, media remains ephemeral.
- Operational monitoring, backups, rate limits and production security review.
- PWA shell assets are cached for offline opening; authenticated API actions, YouTube, generation and uploads still require an internet connection.
- A separate Android client is not included.
- Public publishing is intentionally absent. Uploads remain private for review.
- Confirm the correct Made for Kids audience classification for each upload.

Never send Google passwords or 2FA codes in chat. Authorize only on Google's official consent page.


## Cyberpunk web dashboard

The FastAPI service now serves a responsive Russian-language cyberpunk dashboard at `/`:
- Neon cyan/violet studio overview and system status.
- Content planner: create ideas, list saved items, edit scripts and mark them for human review.
- Production workspace: export a timed storyboard, voiceover text and SRT subtitles for a saved script.
- Persistent media library metadata index in SQLite; authenticated `GET /api/assets` restores the asset list after page reloads and ignores missing or out-of-root files.
- Media library upload for supported image/audio files.
- YouTube analytics view (requires Google OAuth and the YouTube Analytics API).
- Google OAuth connection shortcut.
- Dashboard JSON APIs are protected by the same configured MCP Bearer token. The browser keeps the token in session storage only; use the settings gear to enter or replace it. Do not share the token or put it in a public browser profile.

Dashboard API routes:
- `GET /api/dashboard`
- `GET|POST /api/content`
- `PATCH /api/content/{item_id}`
- `GET /api/publish/status?video_id=VIDEO_ID` (authenticated YouTube processing status)
- `POST /api/production/package`
- `POST /api/render/slideshow` (authenticated FFmpeg MP4 rendering from uploaded image/audio assets)
- `GET /api/render/download?file_path=...` (authenticated download restricted to rendered MP4 files)
- `GET /api/channel`
- `GET /api/analytics?days=28`

The UI does not bypass the production safeguards: paid generation stays disabled unless explicitly enabled server-side, and YouTube uploads remain private.

## Install on Android / desktop

The dashboard is also an installable Progressive Web App (PWA). Serve it over HTTPS, open the service URL in Chrome on Android, then use the browser menu → **Install app** / **Add to Home screen**. On desktop Chrome/Edge use the install icon in the address bar or the browser menu. The service worker caches only the static application shell; API calls, YouTube, uploads, media generation and rendering still require the backend and an internet connection. This is not a native APK and it does not run the backend in the background on a phone.
