import uuid
from datetime import datetime

from pydantic import BaseModel, ConfigDict


class ToolPhotoResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    position: int
    created_at: datetime
    # Généré dynamiquement (URL présignée temporaire) — jamais stocké tel quel.
    url: str
