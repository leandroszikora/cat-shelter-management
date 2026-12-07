"""Application settings, read from environment variables."""

import secrets
from functools import lru_cache
from pathlib import Path
from typing import Annotated, Literal, Self
from zoneinfo import ZoneInfo

from pydantic import Field, SecretStr, field_validator, model_validator
from pydantic_settings import BaseSettings, NoDecode, SettingsConfigDict

# The repository root's .env, for running outside Docker. The file does not exist
# inside the container, where Compose provides the environment variables.
ENV_FILE = Path(__file__).resolve().parents[2].parent.parent / ".env"


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=ENV_FILE,
        # An empty variable means "use the default", so a blank line copied from
        # .env.example never becomes an empty secret.
        env_ignore_empty=True,
        # .env is shared with other services, so it has variables unknown here.
        extra="ignore",
        # Validation errors reach the logs: keep secrets out of them.
        hide_input_in_errors=True,
    )

    # Defaults to the strict value, so a deployment that forgets to set it fails
    # instead of running with development fallbacks.
    environment: Literal["local", "production"] = "production"
    # The default is for local development only.
    database_url: str = (
        "postgresql+psycopg://cat_shelter:cat_shelter@db:5432/cat_shelter"
    )
    # Required outside local development. Locally, a random per-process key is used
    # when unset: anything signed with it stops being valid on restart.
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

    @model_validator(mode="after")
    def require_real_values_outside_local(self) -> Self:
        if self.environment == "local":
            return self
        missing = [
            name.upper()
            for name in ("database_url", "secret_key")
            if name not in self.model_fields_set
        ]
        if missing:
            raise ValueError(
                f"{', '.join(missing)} must be set when ENVIRONMENT is not 'local'"
                " (for local development, set ENVIRONMENT=local)"
            )
        # The key published in .env.example is not a secret.
        if self.secret_key.get_secret_value().startswith("dev-only"):
            raise ValueError("SECRET_KEY is the development key; generate a new one")
        return self


@lru_cache
def get_settings() -> Settings:
    return Settings()
