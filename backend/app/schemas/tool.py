import uuid
from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field

from app.models.tool import TOOL_STATUS_PUBLISHED
from app.schemas.tool_photo import ToolPhotoResponse


class ToolCreate(BaseModel):
    title: str = Field(min_length=1, max_length=200)
    description: str | None = None
    category: str | None = Field(default=None, max_length=100)
    price_per_day: float | None = Field(default=None, ge=0)
    deposit_amount: float | None = Field(default=None, ge=0)
    city: str = Field(min_length=1, max_length=100)
    neighbourhood: str | None = Field(default=None, max_length=100)
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)
    # Optionnel : permet de créer directement un brouillon. Publié par défaut
    # (publier une annonce doit être l'action la plus simple en V1).
    status: str = Field(default=TOOL_STATUS_PUBLISHED, max_length=50)


class ToolUpdate(BaseModel):
    """Tous les champs optionnels — PATCH ne modifie que ce qui est fourni.

    Volontairement absent : `owner_id`, jamais modifiable par l'utilisateur.
    """

    title: str | None = Field(default=None, min_length=1, max_length=200)
    description: str | None = None
    category: str | None = Field(default=None, max_length=100)
    price_per_day: float | None = Field(default=None, ge=0)
    deposit_amount: float | None = Field(default=None, ge=0)
    city: str | None = Field(default=None, min_length=1, max_length=100)
    neighbourhood: str | None = Field(default=None, max_length=100)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)
    status: str | None = Field(default=None, max_length=50)


class ToolResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    owner_id: uuid.UUID
    title: str
    description: str | None
    category: str | None
    price_per_day: float | None
    deposit_amount: float | None
    status: str
    city: str
    neighbourhood: str | None
    latitude: float
    longitude: float
    created_at: datetime
    updated_at: datetime
    photos: list[ToolPhotoResponse] = []


class ToolSearchResult(ToolResponse):
    # Présente uniquement quand une recherche par rayon géographique est demandée.
    distance_km: float | None = None
