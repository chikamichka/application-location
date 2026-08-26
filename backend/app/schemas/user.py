import uuid
from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field

from app.models.user import IdentityStatus


class UserResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    email: str
    first_name: str
    last_name: str
    city: str
    phone: str | None
    identity_status: IdentityStatus
    created_at: datetime
    updated_at: datetime


class UserUpdateRequest(BaseModel):
    """Tous les champs sont optionnels — PATCH ne modifie que ce qui est fourni.

    Volontairement absent : `email` et `identity_status`. L'email touche à
    l'identifiant de connexion (à traiter avec un flux de confirmation dédié,
    hors scope Phase 1) ; `identity_status` n'est modifiable que par le
    webhook Stripe Identity, jamais directement par l'utilisateur.
    """

    first_name: str | None = Field(default=None, min_length=1, max_length=100)
    last_name: str | None = Field(default=None, min_length=1, max_length=100)
    city: str | None = Field(default=None, min_length=1, max_length=100)
    phone: str | None = Field(default=None, max_length=30)
