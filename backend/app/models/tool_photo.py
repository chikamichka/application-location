import uuid

from sqlalchemy import DateTime, ForeignKey, Integer, String, func
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.db.session import Base


class ToolPhoto(Base):
    """Une photo associée à une annonce, stockée dans le bucket S3-compatible
    (voir app/core/storage.py). `storage_key` est le chemin/clé dans le
    bucket — jamais une URL publique en dur, pour rester indépendant du
    fournisseur de stockage (MinIO en dev, R2/B2 en prod plus tard)."""

    __tablename__ = "tool_photos"

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), primary_key=True, default=uuid.uuid4
    )
    tool_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("tools.id"), nullable=False, index=True
    )
    storage_key: Mapped[str] = mapped_column(String(500), nullable=False)
    position: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    created_at: Mapped[DateTime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )
