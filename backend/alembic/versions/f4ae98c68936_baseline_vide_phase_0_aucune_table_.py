"""baseline vide (Phase 0 - aucune table metier)

Revision ID: f4ae98c68936
Revises: 
Create Date: 2026-08-05 03:48:42.947063

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'f4ae98c68936'
down_revision: Union[str, None] = None
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    pass


def downgrade() -> None:
    pass
