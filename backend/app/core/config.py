import json
from functools import lru_cache

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


def _parse_cors(value: str | list | None) -> list[str]:
    """Parse CORS origins from various formats:
    - "*"                        -> ["*"]
    - '["http://a.com"]'         -> ["http://a.com"]
    - "http://a.com,http://b.com"-> ["http://a.com", "http://b.com"]
    - list                       -> as-is
    """
    if value is None:
        return ["http://localhost:3000"]
    if isinstance(value, list):
        return value
    s = str(value).strip()
    if s == "*":
        return ["*"]
    if s.startswith("["):
        try:
            parsed = json.loads(s)
            if isinstance(parsed, list):
                return [str(o).strip() for o in parsed if str(o).strip()]
        except json.JSONDecodeError:
            pass
    return [o.strip() for o in s.split(",") if o.strip()]


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    app_name: str = "CuddleBook"
    environment: str = "local"
    database_url: str = "sqlite:///./cuddlebook.db"
    jwt_secret_key: str = Field(default="change-me-in-production", min_length=16)
    jwt_algorithm: str = "HS256"
    access_token_expire_minutes: int = 15
    refresh_token_expire_days: int = 30

    # Store as raw str to avoid pydantic-settings JSON pre-parsing issues.
    # Use the `cors_origins` property below for the parsed list.
    cors_origins_raw: str = Field(default="http://localhost:3000,http://localhost:5173", alias="CORS_ORIGINS")

    google_client_id: str | None = None
    password_reset_token_expire_minutes: int = 30
    smtp_host: str | None = None
    smtp_port: int = 587
    smtp_username: str | None = None
    smtp_password: str | None = None
    smtp_from_email: str = "no-reply@cuddlebook.local"
    upload_dir: str = "storage/uploads"
    export_dir: str = "storage/exports"
    openai_api_key: str | None = None
    gemini_api_key: str | None = None

    @property
    def cors_origins(self) -> list[str]:
        return _parse_cors(self.cors_origins_raw)


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
