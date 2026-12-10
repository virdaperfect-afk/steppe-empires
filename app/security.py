from pathlib import Path
from cryptography.fernet import Fernet, InvalidToken
from google.oauth2.credentials import Credentials
from .config import settings
from .database import load_secret, save_secret
from datetime import datetime, timezone

SCOPES = [
    "https://www.googleapis.com/auth/youtube.upload",
    "https://www.googleapis.com/auth/youtube.readonly",
    "https://www.googleapis.com/auth/youtube.force-ssl",
    "https://www.googleapis.com/auth/yt-analytics.readonly",
]

def _fernet():
    if not settings.token_encryption_key:
        raise RuntimeError("TOKEN_ENCRYPTION_KEY is required before storing Google credentials.")
    try:
        return Fernet(settings.token_encryption_key.encode("ascii"))
    except (ValueError, UnicodeEncodeError) as exc:
        raise RuntimeError("TOKEN_ENCRYPTION_KEY must be a valid Fernet key.") from exc

def load_credentials():
    path = Path(settings.token_file)
    stored = load_secret("google_oauth_credentials") if settings.database_url else None
    if settings.database_url and not stored:
        return None
    if not settings.database_url and not path.exists():
        return None
    try:
        encrypted = stored.encode("ascii") if settings.database_url else path.read_bytes()
        payload = _fernet().decrypt(encrypted).decode("utf-8")
        credentials = Credentials.from_authorized_user_info(__import__("json").loads(payload), SCOPES)
    except (InvalidToken, ValueError, OSError) as exc:
        raise RuntimeError("Stored Google credentials cannot be decrypted; reconnect Google OAuth.") from exc
    if credentials and credentials.expired and credentials.refresh_token:
        from google.auth.transport.requests import Request
        credentials.refresh(Request())
        save_credentials(credentials)
    return credentials if credentials and credentials.valid else None

def save_credentials(credentials):
    path = Path(settings.token_file)
    encrypted = _fernet().encrypt(credentials.to_json().encode("utf-8"))
    if settings.database_url:
        save_secret("google_oauth_credentials", encrypted.decode("ascii"), datetime.now(timezone.utc).isoformat())
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix(path.suffix + ".tmp")
    temporary.write_bytes(encrypted)
    try:
        temporary.chmod(0o600)
    except OSError:
        pass
    temporary.replace(path)
