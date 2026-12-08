"""Database engine, declarative base, and the per-request session (ADR 0003).

- ``Base`` is the declarative base every module's ``models.py`` inherits from.
  This module imports no models: only ``migrations/env.py`` imports them all.
- ``create_engine_from_settings`` builds the engine; ``app.main.create_app``
  creates one per app and stores its session factory in ``app.state``.
- ``get_db`` is the unit of work: one session per request, shared by every
  repository built for that request. It commits after the path operation
  returns and **before** the response is sent, and rolls back on any error.
  Services and repositories never commit.

Repositories receive the session through ``DbSession``, and services receive
their repository through a provider, so tests can replace either::

    class UserRepository:
        def __init__(self, session: DbSession) -> None:
            self.session = session

    class UserService:
        def __init__(self, repository: UserRepository) -> None:
            self.repository = repository

    def get_users_service(
        repository: Annotated[UserRepository, Depends()],
    ) -> UserService:
        return UserService(repository)
"""

from collections.abc import Iterator
from datetime import datetime
from typing import Annotated

from fastapi import Depends, Request
from sqlalchemy import DateTime, Engine, MetaData, create_engine
from sqlalchemy.orm import DeclarativeBase, Session, sessionmaker

from app.core.config import Settings

# Deterministic constraint and index names, so Alembic autogenerate can find
# and drop them in later migrations.
NAMING_CONVENTION = {
    "ix": "ix_%(column_0_label)s",
    "uq": "uq_%(table_name)s_%(column_0_N_name)s",
    "ck": "ck_%(table_name)s_%(constraint_name)s",
    "fk": "fk_%(table_name)s_%(column_0_name)s_%(referred_table_name)s",
    "pk": "pk_%(table_name)s",
}


class Base(DeclarativeBase):
    metadata = MetaData(naming_convention=NAMING_CONVENTION)
    # Times are stored in UTC as timestamptz: a plain ``Mapped[datetime]`` would
    # otherwise become ``timestamp without time zone``.
    type_annotation_map = {datetime: DateTime(timezone=True)}


SessionFactory = sessionmaker[Session]


def create_engine_from_settings(settings: Settings) -> Engine:
    # pre_ping drops connections the server closed (restarts, idle timeouts).
    return create_engine(settings.database_url, pool_pre_ping=True)


def create_session_factory(engine: Engine) -> SessionFactory:
    # Objects stay readable after the commit, which runs once the path
    # operation has already returned them.
    return sessionmaker(bind=engine, expire_on_commit=False)


def get_session_factory(request: Request) -> SessionFactory:
    return request.app.state.session_factory


def get_db(
    session_factory: Annotated[SessionFactory, Depends(get_session_factory)],
) -> Iterator[Session]:
    with session_factory() as session:
        try:
            yield session
            session.commit()
        except BaseException:
            session.rollback()
            raise


# scope="function" runs the commit before the response is sent: a failed commit
# becomes an error response instead of a 200 for data that was never saved.
# Use this alias everywhere a session is needed so the scope is never forgotten.
DbSession = Annotated[Session, Depends(get_db, scope="function")]
