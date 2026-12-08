"""Add reason to scan results.

Adds a nullable reason column to scan_result. It says why a result is
indeterminate, as defined in docs/engine/policy-result-contract.md. A CHECK
allows only the reasons in that doc, and only on indeterminate results.
Existing indeterminate rows have no reason, so it isn't required.

Revision ID: 89a4215fe768
Revises: 3f9a1c7d5b20
Create Date: 2026-12-08
"""

from typing import Sequence, Union

import sqlalchemy as sa
# Engine CI lints this file without alembic installed, so pylint resolves
# "alembic" to the backend-api/alembic folder.
from alembic import op  # pylint: disable=no-name-in-module

# revision identifiers, used by Alembic.
revision: str = "89a4215fe768"
down_revision: Union[str, Sequence[str], None] = "3f9a1c7d5b20"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Upgrade schema."""
    op.add_column(
        "scan_result", sa.Column("reason", sa.String(length=30), nullable=True)
    )
    op.create_check_constraint(
        "ck_scan_result_reason",
        "scan_result",
        "reason IS NULL OR (status = 'indeterminate' "
        "AND reason IN ('evidence_unavailable', 'needs_review'))",
    )


def downgrade() -> None:
    """Downgrade schema."""
    op.drop_constraint("ck_scan_result_reason", "scan_result", type_="check")
    op.drop_column("scan_result", "reason")
