"""Application settings, read from environment variables."""

import secrets
from functools import lru_cache
from typing import Annotated
from zoneinfo import ZoneInfo

from pydantic import Field, SecretStr, field_validator
from pydantic_settings import BaseSettings, NoDecode, SettingsConfigDict


class Settings(BaseSettings):
    # An empty variable means "use the default", so a blank line copied from
    # .env.example never becomes an empty secret.
    model_config = SettingsConfigDict(env_ignore_empty=True)

    database_url: str = (
        "postgresql+psycopg://cat_shelter:cat_shelter@db:5432/cat_shelter"
    )
    # Random per process when unset: nothing secret is committed, but anything
    # signed with it stops being valid on restart. Set it outside local dev.
    secret_key: SecretStr = Field(
        default_factory=lambda: SecretStr(secrets.token_urlsafe(32))
    )
    # Comma-separated in the environment.
    cors_origins: Annotated[list[str], NoDecode] = ["http://localhost:5173"]
    # The shelter's time zone, used only for display (storage is always UTC).
    timezone: ZoneInfo = ZoneInfo("UTC")

    @field_validator("cors_origins", mode="before")
    @classmethod
    def split_origins(cls, value: object) -> object:
        if isinstance(value, str):
            value = value.split(",")
        if isinstance(value, list):
            # Browsers send origins without a trailing slash.
            return [o.strip().rstrip("/") for o in value if o.strip()]
        return value

    @field_validator("cors_origins")
    @classmethod
    def reject_wildcard(cls, value: list[str]) -> list[str]:
        # With credentials allowed, "*" would let any site act as the user.
        if "*" in value:
            raise ValueError("CORS_ORIGINS must list explicit origins, not '*'")
        return value


@lru_cache
def get_settings() -> Settings:
    return Settings()
