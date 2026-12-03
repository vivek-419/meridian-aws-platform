"""Initial products and sales_summary tables (expand-only)

Revision ID: 0001_initial
Revises:
Create Date: 2026-12-03
"""

from alembic import op
import sqlalchemy as sa

revision = "0001_initial"
down_revision = None
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "products",
        sa.Column("sku", sa.String(length=64), primary_key=True),
        sa.Column("name", sa.String(length=128), nullable=False),
        sa.Column("category", sa.String(length=64), nullable=False),
        sa.Column("unit_price_cents", sa.Integer(), nullable=False),
    )
    op.create_table(
        "sales_summary",
        sa.Column("sku", sa.String(length=64), primary_key=True),
        sa.Column("total_qty", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("total_revenue_cents", sa.Integer(), nullable=False, server_default="0"),
    )
    # Seed initial regulated-retail catalog items
    op.execute(
        """
        INSERT INTO products (sku, name, category, unit_price_cents) VALUES
        ('MED-KIT-01', 'Sterile Compliance Kit A', 'Medical', 4500),
        ('MED-KIT-02', 'Cold-Chain Sensor Pack', 'Logistics', 12900),
        ('AUDIT-LOG-01', 'Tamper-Evident Seal Bundle', 'Compliance', 2900)
        ON CONFLICT (sku) DO NOTHING;
        """
    )


def downgrade() -> None:
    op.drop_table("sales_summary")
    op.drop_table("products")
