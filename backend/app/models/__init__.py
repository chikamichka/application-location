"""Importe tous les modèles pour qu'ils soient enregistrés sur Base.metadata
avant qu'Alembic ne fasse son autogenerate (voir alembic/env.py).
"""

from app.models.availability_slot import AvailabilitySlot
from app.models.booking import Booking
from app.models.dispute import Dispute
from app.models.identity_verification import IdentityVerification
from app.models.message import Message
from app.models.review import Review
from app.models.tool import Tool
from app.models.tool_photo import ToolPhoto
from app.models.user import IdentityStatus, User

__all__ = [
    "User",
    "IdentityStatus",
    "IdentityVerification",
    "Tool",
    "ToolPhoto",
    "AvailabilitySlot",
    "Booking",
    "Review",
    "Message",
    "Dispute",
]
