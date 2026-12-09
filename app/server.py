import secrets
from itsdangerous import URLSafeTimedSerializer, BadSignature, SignatureExpired
from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import RedirectResponse, JSONResponse
from google_auth_oauthlib.flow import Flow
from mcp.server.fastmcp import FastMCP

from .config import settings
from .security import SCOPES, save_credentials, load_credentials
from .youtube import channel_overview, recent_videos, upload_private

mcp = FastMCP("Virda YouTube Manager", stateless_http=True)
api = FastAPI(title=settings.app_name)

def state_serializer():
    if not settings.oauth_state_secret:
        raise RuntimeError("OAUTH_STATE_SECRET must be configured.")
    return URLSafeTimedSerializer(settings.oauth_state_secret, salt="google-oauth-state")

@api.get("/health")
def health():
    return {"ok": True, "service": settings.app_name, "mcp": "/mcp",
            "google_oauth_configured": bool(settings.google_client_id and settings.google_client_secret),
            "token_encryption_configured": bool(settings.token_encryption_key)}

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
    oauth = create_oauth_flow()
    url, raw_state = oauth.authorization_url(
        access_type="offline", include_granted_scopes="true", prompt="consent"
    )
    signed_state = state_serializer().dumps(raw_state)
    return RedirectResponse(url.replace(raw_state, signed_state))

@api.get("/oauth/callback")
def oauth_callback(code: str, state: str):
    try:
        raw_state = state_serializer().loads(state, max_age=600)
    except SignatureExpired:
        raise HTTPException(400, "OAuth state expired. Start the connection again.")
    except BadSignature:
        raise HTTPException(400, "Invalid OAuth state.")
    oauth = create_oauth_flow(raw_state)
    oauth.fetch_token(code=code, state=raw_state)
    save_credentials(oauth.credentials)
    return JSONResponse({"connected": True, "message": "Google authorization saved securely."})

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
def upload_review_video(file_path: str, title: str, description: str,
                        tags: list[str] | None = None,
                        made_for_kids: bool = True) -> dict:
    """Upload a server-side media file as PRIVATE for human review; never publishes publicly."""
    return upload_private(file_path, title, description, tags, made_for_kids)

api.mount("/mcp", mcp.streamable_http_app())
app = api
