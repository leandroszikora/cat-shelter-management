from zoneinfo import ZoneInfo

import pytest
from httpx import AsyncClient
from pydantic import ValidationError

from app.core.config import Settings


def test_settings_are_read_from_the_environment(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    monkeypatch.setenv("DATABASE_URL", "postgresql+psycopg://u:p@host:5432/db")
    monkeypatch.setenv("SECRET_KEY", "test-secret")
    monkeypatch.setenv("CORS_ORIGINS", "http://a.test/, http://b.test")
    monkeypatch.setenv("TIMEZONE", "Europe/Madrid")

    settings = Settings()

    assert settings.database_url == "postgresql+psycopg://u:p@host:5432/db"
    assert settings.secret_key.get_secret_value() == "test-secret"
    assert settings.cors_origins == ["http://a.test", "http://b.test"]
    assert settings.timezone == ZoneInfo("Europe/Madrid")


def test_empty_secret_key_falls_back_to_a_random_one(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    monkeypatch.setenv("SECRET_KEY", "")

    first, second = Settings(), Settings()

    assert len(first.secret_key.get_secret_value()) >= 32
    assert first.secret_key != second.secret_key


def test_wildcard_cors_origin_is_rejected() -> None:
    with pytest.raises(ValidationError):
        Settings(cors_origins="*")


@pytest.mark.anyio
@pytest.mark.parametrize(
    ("origin", "allowed"),
    [("http://allowed.test", True), ("http://other.test", False)],
)
async def test_cors_allows_credentials_only_for_listed_origins(
    client: AsyncClient, origin: str, allowed: bool
) -> None:
    response = await client.options(
        "/api/v1/health",
        headers={"Origin": origin, "Access-Control-Request-Method": "GET"},
    )

    assert (response.headers.get("access-control-allow-origin") == origin) is allowed
    if allowed:
        assert response.headers["access-control-allow-credentials"] == "true"
