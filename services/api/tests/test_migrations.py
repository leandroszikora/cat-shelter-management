from alembic import command
from alembic.config import Config
from alembic.script import ScriptDirectory
from sqlalchemy import Engine, text


def test_the_test_database_is_migrated_to_the_single_head(
    db_engine: Engine, alembic_config: Config
) -> None:
    script = ScriptDirectory.from_config(alembic_config)

    with db_engine.connect() as connection:
        current = connection.scalar(text("SELECT version_num FROM alembic_version"))

    # More than one head means two branches added migrations in parallel.
    assert len(script.get_heads()) == 1
    assert current == script.get_current_head()


def test_models_match_the_migrations(db_engine: Engine, alembic_config: Config) -> None:
    # Fails when a model changed without a migration (`alembic check`).
    command.check(alembic_config)


def test_migrations_can_be_rolled_back_and_reapplied(
    db_engine: Engine, alembic_config: Config
) -> None:
    command.downgrade(alembic_config, "base")
    command.upgrade(alembic_config, "head")
