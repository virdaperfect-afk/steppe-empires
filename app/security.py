import json
from pathlib import Path
from google.oauth2.credentials import Credentials
from .config import settings

SCOPES = [
    "https://www.googleapis.com/auth/youtube.upload",
    "https://www.googleapis.com/auth/youtube.readonly",
    "https://www.googleapis.com/auth/youtube.force-ssl",
    "https://www.googleapis.com/auth/yt-analytics.readonly",
]

def load_credentials():
    path = Path(settings.token_file)
    if not path.exists():
        return None
    credentials = Credentials.from_authorized_user_info(
        json.loads(path.read_text(encoding="utf-8")), SCOPES
    )
    if credentials and credentials.expired and credentials.refresh_token:
        from google.auth.transport.requests import Request
        credentials.refresh(Request())
        save_credentials(credentials)
    return credentials if credentials and credentials.valid else None

def save_credentials(credentials):
    path = Path(settings.token_file)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(credentials.to_json(), encoding="utf-8")
    try:
        path.chmod(0o600)
    except OSError:
        pass
