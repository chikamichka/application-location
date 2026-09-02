import uuid

from sqlalchemy import DateTime, ForeignKey, Numeric, String, Text, func
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.db.session import Base

# `status` reste un String libre (décision Phase 1, pas encore un enum DB —
# prématuré vu que d'autres valeurs métier pourraient s'ajouter plus tard,
# ex. "suspended"). Ces deux constantes sont la convention Python appliquée
# dès la Phase 2 : "draft" = jamais retourné par la recherche (4.5),
# "published" = valeur par défaut à la création (publier une annonce doit
# être l'action la plus simple possible pour l'utilisateur en V1).
TOOL_STATUS_DRAFT = "draft"
TOOL_STATUS_PUBLISHED = "published"
# Soft-delete plutôt que suppression physique : préserve l'intégrité
# référentielle pour les phases futures (bookings/reviews pointeront vers
# tool_id) même après qu'un propriétaire a retiré son annonce.
TOOL_STATUS_DELETED = "deleted"


class Tool(Base):
    """Annonce d'outil. Logique complète depuis la Phase 2 (CRUD, photos,
    disponibilité, recherche) — structure seulement en Phase 1."""

    __tablename__ = "tools"

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), primary_key=True, default=uuid.uuid4
    )
    owner_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id"), nullable=False, index=True
    )
    title: Mapped[str] = mapped_column(String(200), nullable=False)
    description: Mapped[str | None] = mapped_column(Text, nullable=True)
    category: Mapped[str | None] = mapped_column(String(100), nullable=True)
    price_per_day: Mapped[float | None] = mapped_column(Numeric(10, 2), nullable=True)
    deposit_amount: Mapped[float | None] = mapped_column(Numeric(10, 2), nullable=True)
    status: Mapped[str] = mapped_column(
        String(50), nullable=False, default=TOOL_STATUS_PUBLISHED
    )
    city: Mapped[str] = mapped_column(String(100), nullable=False)
    neighbourhood: Mapped[str | None] = mapped_column(String(100), nullable=True)
    latitude: Mapped[float] = mapped_column(Numeric(9, 6), nullable=False)
    longitude: Mapped[float] = mapped_column(Numeric(9, 6), nullable=False)
    created_at: Mapped[DateTime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )
    updated_at: Mapped[DateTime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), onupdate=func.now(), nullable=False
    )
