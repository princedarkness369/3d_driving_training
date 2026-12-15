"""Application settings loaded from backend/.env."""
from functools import lru_cache
from pathlib import Path

from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

BACKEND_DIR = Path(__file__).resolve().parents[2]


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=BACKEND_DIR / ".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    DATABASE_URL: str
    JWT_SECRET_KEY: str
    CORS_ORIGINS: str = ""
    # Instructor sign-up is disabled while this is empty.
    INSTRUCTOR_INVITE_CODE: str = ""
    APP_TIMEZONE: str = "Asia/Amman"
    JWT_ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 60 * 8
    LOGIN_MAX_ATTEMPTS: int = 5
    LOGIN_WINDOW_SECONDS: int = 300

    @field_validator("JWT_SECRET_KEY")
    @classmethod
    def _strong_secret(cls, value: str) -> str:
        if len(value) < 32 or value.startswith("replace_with"):
            raise ValueError("JWT_SECRET_KEY must be a random string of at least 32 characters")
        return value

    @property
    def cors_origin_list(self) -> list[str]:
        return [origin.strip() for origin in self.CORS_ORIGINS.split(",") if origin.strip()]


@lru_cache
def get_settings() -> Settings:
    return Settings()
