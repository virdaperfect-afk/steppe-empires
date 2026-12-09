# Virda YouTube Manager v0.1 — starter

A single-channel FastAPI + MCP Streamable HTTP starter for managing a YouTube channel.

## Included
- `/health` health check.
- `/oauth/start` and `/oauth/callback` Google OAuth flow.
- MCP tools: `connection_status`, `get_channel_overview`, `get_recent_videos`, `upload_review_video`.
- Uploads are private only for human review; public publishing is not implemented.
- `made_for_kids` defaults to true; confirm the correct audience classification for each video.

## Local setup
1. Create a Google Cloud project and enable YouTube Data API v3.
2. Configure OAuth consent and create an OAuth Client ID (Web application).
3. Add redirect URI `http://localhost:8000/oauth/callback`.
4. Copy `.env.example` to `.env` and set credentials.
5. Install Python 3.12+, then run `pip install -r requirements.txt`.
6. Run `uvicorn app.server:app --reload --port 8000`.
7. Visit `http://localhost:8000/oauth/start` and approve access.
8. MCP endpoint: `http://localhost:8000/mcp`.

## Important limitations
This is an initial scaffold, not a production-ready channel manager. OAuth tokens are currently stored as a local JSON file and require stronger encryption and access controls before public deployment. OAuth state handling needs a signed, expiring session store. Add MCP authentication before exposing the service publicly.

The upload tool expects a file path on the server filesystem; a remote deployment needs an authenticated media-upload/storage workflow. No public publishing, video generation, scheduling, analytics reporting, Android app, or autonomous background agent is implemented yet.

A remote MCP server does not automatically connect to ChatGPT. Deployment, HTTPS, authentication, and explicit connection through a supported ChatGPT app/connector configuration are required. Availability depends on the user's plan and workspace settings.

Never share Google passwords or 2FA codes. Google authorization must happen on Google's own consent page.
