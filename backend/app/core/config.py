from functools import lru_cache
from typing import List

from pydantic import field_validator, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


_DEV_DEFAULT_SECRET = "dev-only-change-this-in-production-64-byte-secret-key-kprit-2026"


class Settings(BaseSettings):
    """Application settings loaded from environment variables or .env file."""

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    APP_NAME: str = "KPRIT Campus Connect API"
    APP_ENV: str = "development"  # development | staging | production
    DEBUG: bool = True
    ENABLE_DOCS: bool = True
    API_V1_PREFIX: str = "/api/v1"

    DATABASE_URL: str = "sqlite:///./kprit_campus.db"

    SECRET_KEY: str = _DEV_DEFAULT_SECRET
    JWT_ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 15
    REFRESH_TOKEN_EXPIRE_DAYS: int = 14
    EMAIL_VERIFICATION_EXPIRE_MINUTES: int = 15
    PASSWORD_RESET_EXPIRE_MINUTES: int = 15

    MAX_FAILED_LOGIN_ATTEMPTS: int = 5
    LOCKOUT_MINUTES: int = 15
    RATE_LIMIT_REQUESTS_PER_MINUTE: int = 120
    AUTH_RATE_LIMIT_PER_MINUTE: int = 30

    CORS_ORIGINS: str = "*"

    # Demo seeding must stay disabled in production
    DEMO_SEED_ENABLED: bool = True

    # Student ID institutional verification: database | external_api
    ROSTER_VERIFICATION_MODE: str = "database"
    INSTITUTIONAL_ROSTER_API_URL: str = ""
    INSTITUTIONAL_ROSTER_API_KEY: str = ""

    # Email provider: console | smtp | sendgrid
    EMAIL_PROVIDER: str = "console"
    EMAIL_FROM: str = "noreply@kprit.ac.in"
    SMTP_HOST: str = ""
    SMTP_PORT: int = 587
    SMTP_USERNAME: str = ""
    SMTP_PASSWORD: str = ""
    SMTP_USE_TLS: bool = True
    SENDGRID_API_KEY: str = ""
    APP_PUBLIC_BASE_URL: str = "http://localhost:8000"
    FRONTEND_PUBLIC_URL: str = "http://localhost:8080"

    # Firebase Cloud Messaging
    FIREBASE_CREDENTIALS_JSON: str = ""
    FIREBASE_PROJECT_ID: str = ""

    @field_validator("DATABASE_URL", mode="before")
    @classmethod
    def normalize_database_url(cls, value: str) -> str:
        url = (value or "").strip()
        if url.startswith("postgres://"):
            return "postgresql+psycopg://" + url[len("postgres://"):]
        if url.startswith("postgresql://"):
            return "postgresql+psycopg://" + url[len("postgresql://"):]
        return url

    @model_validator(mode="after")
    def enforce_production_guards(self):
        if self.is_production:
            self.DEBUG = False
            self.DEMO_SEED_ENABLED = False
            if self.SECRET_KEY == _DEV_DEFAULT_SECRET or len(self.SECRET_KEY) < 32:
                raise ValueError(
                    "Production startup blocked: set a strong SECRET_KEY (>= 32 characters) in environment variables."
                )
        return self

    @property
    def cors_origins_list(self) -> List[str]:
        raw = self.CORS_ORIGINS.strip()
        if raw == "*":
            return ["*"]
        return [o.strip() for o in raw.split(",") if o.strip()]

    @property
    def is_production(self) -> bool:
        return self.APP_ENV.lower() == "production"


@lru_cache
def get_settings() -> Settings:
    return Settings()
