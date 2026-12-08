"""initial empty revision

Revision ID: 1db0d85cb86a
Revises:
Create Date: 2026-12-08 16:56:23.258763+00:00

"""

from collections.abc import Sequence

# revision identifiers, used by Alembic.
revision: str = "1db0d85cb86a"
down_revision: str | Sequence[str] | None = None
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    pass


def downgrade() -> None:
    pass
