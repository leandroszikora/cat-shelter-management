"""Alembic environment (ADR 0003).

This is the only place that imports every module's ``models``: they register
their tables on ``Base.metadata``, which autogenerate compares to the database.
New modules are picked up automatically, as long as their tables live in
``app/modules/<domain>/models.py``.

The database URL comes from the app settings (``DATABASE_URL``), unless the
caller already set ``sqlalchemy.url`` (the test suite does, to migrate the test
database).
"""

import importlib
import importlib.util
import pkgutil
from logging.config import fileConfig

from alembic import context
from sqlalchemy import engine_from_config, pool

import app.modules
from app.core.config import get_settings
from app.core.db import Base

config = context.config

if config.config_file_name is not None and config.attributes.get(
    "configure_logger", True
):
    fileConfig(config.config_file_name)


def import_all_models() -> None:
    for module in pkgutil.iter_modules(app.modules.__path__):
        if not module.ispkg:
            continue
        name = f"{app.modules.__name__}.{module.name}.models"
        if importlib.util.find_spec(name) is not None:
            importlib.import_module(name)


import_all_models()
target_metadata = Base.metadata

if not config.get_main_option("sqlalchemy.url"):
    # "%" is ConfigParser's interpolation character (e.g. in URL-encoded passwords).
    config.set_main_option(
        "sqlalchemy.url", get_settings().database_url.replace("%", "%%")
    )


def run_migrations_offline() -> None:
    """Emit SQL to stdout instead of running it (``alembic upgrade --sql``)."""
    context.configure(
        url=config.get_main_option("sqlalchemy.url"),
        target_metadata=target_metadata,
        literal_binds=True,
        dialect_opts={"paramstyle": "named"},
        compare_type=True,
    )
    with context.begin_transaction():
        context.run_migrations()


def run_migrations_online() -> None:
    connectable = engine_from_config(
        config.get_section(config.config_ini_section, {}),
        prefix="sqlalchemy.",
        poolclass=pool.NullPool,
    )
    with connectable.connect() as connection:
        context.configure(
            connection=connection, target_metadata=target_metadata, compare_type=True
        )
        with context.begin_transaction():
            context.run_migrations()


if context.is_offline_mode():
    run_migrations_offline()
else:
    run_migrations_online()
