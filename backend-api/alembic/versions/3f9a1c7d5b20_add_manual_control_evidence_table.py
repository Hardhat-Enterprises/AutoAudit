"""add manual_control_evidence table

Revision ID: 3f9a1c7d5b20
Revises: 9871fcfac804
Create Date: 2026-11-30

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = "3f9a1c7d5b20"
down_revision: Union[str, Sequence[str], None] = "9871fcfac804"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Upgrade schema."""
    op.create_table(
        "manual_control_evidence",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("user_id", sa.Integer(), nullable=False),
        sa.Column("control_id", sa.String(length=50), nullable=False),
        sa.Column("source_filename", sa.String(length=512), nullable=False),
        sa.Column("sha256", sa.String(length=64), nullable=False),
        sa.Column("size_bytes", sa.Integer(), nullable=False),
        sa.Column("file_bytes_encrypted", sa.LargeBinary(), nullable=False),
        sa.Column(
            "status",
            sa.String(length=25),
            server_default="pending_review",
            nullable=False,
        ),
        sa.Column(
            "created_at", sa.DateTime(), server_default=sa.text("now()"), nullable=False
        ),
        sa.ForeignKeyConstraint(["user_id"], ["user.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(
        op.f("ix_manual_control_evidence_control_id"),
        "manual_control_evidence",
        ["control_id"],
        unique=False,
    )


def downgrade() -> None:
    """Downgrade schema."""
    op.drop_index(
        op.f("ix_manual_control_evidence_control_id"),
        table_name="manual_control_evidence",
    )
    op.drop_table("manual_control_evidence")
