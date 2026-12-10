from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    app_name: str = "Virda YouTube Manager"
    google_client_id: str = ""
    google_client_secret: str = ""
    google_redirect_uri: str = "http://localhost:8000/oauth/callback"
    token_file: str = "data/google-token.enc"
    token_encryption_key: str = ""
    oauth_state_secret: str = ""
    mcp_bearer_token: str = ""
    max_upload_bytes: int = 2_000_000_000
    upload_dir: str = "data/uploads"
    database_file: str = "data/virda.sqlite3"
    database_url: str = ""
    object_storage_endpoint_url: str = ""
    object_storage_bucket: str = ""
    object_storage_access_key_id: str = ""
    object_storage_secret_access_key: str = ""
    object_storage_region: str = "auto"
    gemini_api_key: str = ""
    gemini_model: str = "gemini-2.5-flash-lite"
    video_provider: str = "none"
    video_api_key: str = ""
    tts_provider: str = "none"
    tts_api_key: str = ""
    fal_api_key: str = ""
    fal_generation_enabled: bool = False
    fal_image_endpoint: str = "google/nano-banana-3"
    fal_video_endpoint: str = "alibaba/happy-wan/text-to-video"
    fal_tts_endpoint: str = "elevenlabs/tts/eleven-v4"
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")


settings = Settings()
