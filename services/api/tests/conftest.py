import os
from collections.abc import AsyncIterator, Iterator
from pathlib import Path

import pytest
from alembic import command
from alembic.config import Config
from fastapi import FastAPI
from httpx import ASGITransport, AsyncClient
from sqlalchemy import URL, Engine, create_engine, make_url, text

from app.core.config import Settings, get_settings
from app.main import create_app

API_DIR = Path(__file__).resolve().parents[1]


def _test_database_url() -> URL:
    """The test database: TEST_DATABASE_URL, or DATABASE_URL's database + "_test".

    Read before ``isolated_settings`` clears the environment. The tests drop and
    recreate the schema, so they refuse any database whose name doesn't end in
    "_test" (it would be the development database).
    """
    if raw := os.environ.get("TEST_DATABASE_URL"):
        url = make_url(raw)
    else:
        url = make_url(Settings(environment="local").database_url)
        url = url.set(database=f"{url.database}_test")
    if not (url.database or "").endswith("_test"):
        raise pytest.UsageError(
            f"Refusing to run tests against {url.database!r}: "
            "the test database name must end in '_test'."
        )
    return url


@pytest.fixture(autouse=True)
def isolated_settings(monkeypatch: pytest.MonkeyPatch) -> None:
    """Keep the developer's shell and .env out of the tests."""
    monkeypatch.setitem(Settings.model_config, "env_file", None)
    for name in Settings.model_fields:
        monkeypatch.delenv(name.upper(), raising=False)
    monkeypatch.setenv("ENVIRONMENT", "local")
    get_settings.cache_clear()


@pytest.fixture(scope="session")
def database_url() -> URL:
    return _test_database_url()


def _create_database_if_missing(url: URL) -> None:
    server = create_engine(url.set(database="postgres"), isolation_level="AUTOCOMMIT")
    try:
        with server.connect() as connection:
            exists = connection.scalar(
                text("SELECT 1 FROM pg_database WHERE datname = :name"),
                {"name": url.database},
            )
            if not exists:
                # The name comes from our own config and ends in "_test".
                connection.execute(text(f'CREATE DATABASE "{url.database}"'))
    finally:
        server.dispose()


def _alembic_config(url: URL) -> Config:
    config = Config(API_DIR / "alembic.ini")
    config.set_main_option(
        "sqlalchemy.url", url.render_as_string(hide_password=False).replace("%", "%%")
    )
    # Leave pytest's logging alone.
    config.attributes["configure_logger"] = False
    return config


@pytest.fixture(scope="session")
def db_engine(database_url: URL) -> Iterator[Engine]:
    """A test database with a fresh schema, migrated to head once per session."""
    _create_database_if_missing(database_url)
    engine = create_engine(database_url)
    with engine.begin() as connection:
        connection.execute(text("DROP SCHEMA public CASCADE"))
        connection.execute(text("CREATE SCHEMA public"))
    command.upgrade(_alembic_config(database_url), "head")
    yield engine
    engine.dispose()


@pytest.fixture
def alembic_config(database_url: URL) -> Config:
    """Alembic pointed at the test database."""
    return _alembic_config(database_url)


@pytest.fixture
def clean_db(db_engine: Engine) -> Iterator[Engine]:
    """The migrated test database, emptied after the test.

    Tests commit for real (``get_db`` is the unit of work under test), so data
    is removed afterwards instead of rolling back an outer transaction.
    """
    yield db_engine
    with db_engine.begin() as connection:
        tables = connection.scalars(
            text(
                "SELECT quote_ident(tablename) FROM pg_tables "
                "WHERE schemaname = 'public' AND tablename <> 'alembic_version'"
            )
        ).all()
        if tables:
            connection.execute(text(f"TRUNCATE {', '.join(tables)} CASCADE"))


@pytest.fixture
def settings(database_url: URL) -> Settings:
    return Settings(
        cors_origins=["http://allowed.test"],
        database_url=database_url.render_as_string(hide_password=False),
    )


@pytest.fixture
def app(settings: Settings) -> Iterator[FastAPI]:
    app = create_app(settings)
    yield app
    # The test client doesn't run the lifespan, which would dispose of it.
    app.state.engine.dispose()


@pytest.fixture
async def client(app: FastAPI) -> AsyncIterator[AsyncClient]:
    # Unhandled errors become 500 responses, as for a real client, instead of
    # being raised in the test.
    transport = ASGITransport(app=app, raise_app_exceptions=False)
    async with AsyncClient(transport=transport, base_url="http://api.test") as client:
        yield client
