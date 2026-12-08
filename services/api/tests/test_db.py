"""The per-request session and its unit of work (``app.core.db.get_db``).

A throwaway table and a repository/service pair wired like a real module's
(ADR 0003) exercise the commit and rollback paths over HTTP.
"""

from collections.abc import Iterator
from datetime import datetime
from typing import Annotated

import pytest
from fastapi import APIRouter, Depends, FastAPI, HTTPException, status
from httpx import AsyncClient
from sqlalchemy import Engine, ForeignKey, MetaData, text
from sqlalchemy.dialects import postgresql
from sqlalchemy.orm import DeclarativeBase, Mapped, Session, mapped_column
from sqlalchemy.schema import CreateTable

from app.core.db import NAMING_CONVENTION, Base, DbSession


class ProbeRepository:
    def __init__(self, session: DbSession) -> None:
        self.session = session

    def add(self, value: int) -> None:
        self.session.execute(
            text("INSERT INTO uow_probe (value) VALUES (:value)"), {"value": value}
        )


class ProbeService:
    def __init__(self, repository: ProbeRepository) -> None:
        self.repository = repository

    def add_all(self, *values: int) -> None:
        for value in values:
            self.repository.add(value)


def get_probe_service(
    repository: Annotated[ProbeRepository, Depends()],
) -> ProbeService:
    return ProbeService(repository)


ProbeServiceDep = Annotated[ProbeService, Depends(get_probe_service)]

router = APIRouter(prefix="/probe")


@router.post("/{value}", status_code=status.HTTP_201_CREATED)
def add(value: int, service: ProbeServiceDep) -> None:
    service.add_all(value)


@router.post("/{value}/then-fail")
def add_then_fail(value: int, service: ProbeServiceDep) -> None:
    service.add_all(value)
    raise HTTPException(status.HTTP_409_CONFLICT)


@router.post("/{value}/twice")
def add_twice(value: int, service: ProbeServiceDep) -> None:
    # The unique constraint is deferred, so the violation surfaces at commit.
    service.add_all(value, value)


@router.get("/shared-session")
def shared_session(
    first: Annotated[ProbeRepository, Depends()],
    second: Annotated[ProbeRepository, Depends(use_cache=False)],
) -> dict[str, bool]:
    return {"shared": first.session is second.session}


@pytest.fixture
def probe_table(clean_db: Engine) -> Iterator[Engine]:
    with clean_db.begin() as connection:
        connection.execute(
            text(
                "CREATE TABLE uow_probe ("
                " id serial PRIMARY KEY,"
                " value integer NOT NULL,"
                " CONSTRAINT uq_uow_probe_value UNIQUE (value)"
                " DEFERRABLE INITIALLY DEFERRED)"
            )
        )
    yield clean_db
    with clean_db.begin() as connection:
        connection.execute(text("DROP TABLE uow_probe"))


@pytest.fixture
def app(app: FastAPI) -> FastAPI:
    app.include_router(router)
    return app


def stored_values(engine: Engine) -> list[int]:
    with Session(engine) as session:
        return list(session.scalars(text("SELECT value FROM uow_probe ORDER BY 1")))


@pytest.mark.anyio
async def test_changes_are_committed_when_the_endpoint_returns(
    client: AsyncClient, probe_table: Engine
) -> None:
    response = await client.post("/probe/1")

    assert response.status_code == 201
    assert stored_values(probe_table) == [1]


@pytest.mark.anyio
async def test_changes_are_rolled_back_when_the_endpoint_raises(
    client: AsyncClient, probe_table: Engine
) -> None:
    response = await client.post("/probe/1/then-fail")

    assert response.status_code == 409
    assert stored_values(probe_table) == []


@pytest.mark.anyio
async def test_a_failed_commit_returns_an_error_not_a_success(
    client: AsyncClient, probe_table: Engine
) -> None:
    # The commit must run before the response is sent: otherwise the client
    # would get a 200 for data that was never saved.
    response = await client.post("/probe/1/twice")

    assert response.status_code == 500
    assert stored_values(probe_table) == []


@pytest.mark.anyio
async def test_repositories_in_a_request_share_one_session(
    client: AsyncClient,
) -> None:
    # No database needed: the session never opens a connection here.
    response = await client.get("/probe/shared-session")

    assert response.json() == {"shared": True}


class ProbeBase(DeclarativeBase):
    # Same configuration as Base, on its own metadata so these throwaway tables
    # never reach Base.metadata (and `alembic check`).
    metadata = MetaData(naming_convention=NAMING_CONVENTION)
    type_annotation_map = Base.type_annotation_map


class Owner(ProbeBase):
    __tablename__ = "owner"

    id: Mapped[int] = mapped_column(primary_key=True)


class Pet(ProbeBase):
    __tablename__ = "pet"

    id: Mapped[int] = mapped_column(primary_key=True)
    owner_id: Mapped[int] = mapped_column(ForeignKey("owner.id"))
    tag: Mapped[str] = mapped_column(unique=True)
    born_at: Mapped[datetime]


def test_base_names_constraints_deterministically() -> None:
    ddl = str(CreateTable(Pet.__table__).compile(dialect=postgresql.dialect()))

    assert "CONSTRAINT pk_pet PRIMARY KEY" in ddl
    assert "CONSTRAINT fk_pet_owner_id_owner FOREIGN KEY" in ddl
    assert "CONSTRAINT uq_pet_tag UNIQUE" in ddl


def test_base_stores_datetimes_as_timestamptz() -> None:
    ddl = str(CreateTable(Pet.__table__).compile(dialect=postgresql.dialect()))

    assert "born_at TIMESTAMP WITH TIME ZONE NOT NULL" in ddl
