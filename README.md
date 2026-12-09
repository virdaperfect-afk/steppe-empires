# Virda YouTube Manager v0.2

FastAPI + MCP Streamable HTTP starter for a single YouTube channel.

## Included now
- Health endpoint at `/health`.
- Google OAuth start/callback with signed, expiring state.
- Encrypted Google OAuth token file using Fernet.
- MCP tools: `connection_status`, `get_channel_overview`, `get_recent_videos`, `get_channel_analytics`, `upload_review_video`.
- Uploads are hard-coded to **private** for human review; no public publishing tool exists.
- File existence and size validation before upload.
- Made-for-kids flag is explicit in the upload tool and defaults to true. Set it accurately for each video.

## Local setup
1. Enable YouTube Data API v3 in Google Cloud.
2. Create OAuth Client ID (Web application), add redirect URI `http://localhost:8000/oauth/callback`.
3. Copy `.env.example` to `.env`; fill Google client credentials.
4. Generate a Fernet key and a long random OAuth state secret (commands below).
5. Install Python 3.12+, run `pip install -r requirements.txt`.
6. Run `uvicorn app.server:app --reload --port 8000`.
7. Open `http://localhost:8000/oauth/start` and approve on Google's own page.
8. MCP endpoint: `http://localhost:8000/mcp`.

Generate secrets:
```bash
python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"
python -c "import secrets; print(secrets.token_urlsafe(48))"
```

## Render deployment
The included `render.yaml` defines a persistent disk for encrypted tokens. Set all environment variables in Render. Set `GOOGLE_REDIRECT_URI` to the exact public callback URL and add that same URL to Google Cloud OAuth client configuration.

## Safety and remaining work
This is not yet a production-ready public service. The MCP endpoint is protected by a fail-closed static Bearer token. Set a long random `MCP_BEARER_TOKEN` before using it. Confirm that the target ChatGPT connector supports the configured authentication method before attempting to connect; if it requires OAuth-based MCP authorization, implement that provider instead of weakening this gate. OAuth token encryption protects stored tokens at rest, but secrets must be stored in the host's secret manager and backups protected.

The upload tool currently accepts a file path on the server filesystem; a remote deployment still needs a secure media upload/storage workflow. Video generation, editing/rendering pipeline, scheduling, analytics reporting, approval dashboard, Android client, and background job runner are not implemented yet.

A remote MCP server does not automatically connect to ChatGPT. It needs HTTPS deployment and an explicit connection through a supported ChatGPT app/connector configuration. Availability depends on plan and workspace settings.

Never send Google passwords or 2FA codes in chat. Authorize only on Google's official consent page.
