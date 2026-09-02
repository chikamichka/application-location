"""Service de disponibilité des outils.

Isolé ici (pas inline dans un endpoint) car explicitement demandé par le
brief Phase 2 : `is_tool_available` sera rappelée telle quelle en Phase 4
pour valider qu'une réservation ne chevauche pas une date déjà bloquée.

Modèle de données : une ligne `AvailabilitySlot` par date bloquée.
L'absence de ligne pour une date = disponible par défaut (pas besoin de
créer des millions de lignes "disponible" pour rien).
"""

from datetime import date, timedelta
from uuid import UUID

from sqlalchemy.orm import Session

from app.models.availability_slot import AvailabilitySlot


def _date_range(start_date: date, end_date: date) -> list[date]:
    if end_date < start_date:
        raise ValueError("end_date doit être postérieure ou égale à start_date")
    days = (end_date - start_date).days
    return [start_date + timedelta(days=offset) for offset in range(days + 1)]


def set_availability(
    db: Session, tool_id: UUID, start_date: date, end_date: date, is_blocked: bool
) -> None:
    """Bloque ou débloque toutes les dates de la plage [start_date, end_date]
    (bornes incluses) pour un outil donné. Upsert par date."""
    existing_slots = {
        slot.date: slot
        for slot in db.query(AvailabilitySlot)
        .filter(
            AvailabilitySlot.tool_id == tool_id,
            AvailabilitySlot.date >= start_date,
            AvailabilitySlot.date <= end_date,
        )
        .all()
    }

    for day in _date_range(start_date, end_date):
        slot = existing_slots.get(day)
        if slot is None:
            db.add(AvailabilitySlot(tool_id=tool_id, date=day, is_blocked=is_blocked))
        else:
            slot.is_blocked = is_blocked
            db.add(slot)

    db.commit()


def get_availability(
    db: Session, tool_id: UUID, start_date: date, end_date: date
) -> dict[date, bool]:
    """Renvoie {date: is_blocked} pour chaque jour de la plage. Une date
    absente du résultat de la requête DB est considérée disponible."""
    blocked_dates = {
        slot.date
        for slot in db.query(AvailabilitySlot)
        .filter(
            AvailabilitySlot.tool_id == tool_id,
            AvailabilitySlot.date >= start_date,
            AvailabilitySlot.date <= end_date,
            AvailabilitySlot.is_blocked.is_(True),
        )
        .all()
    }
    return {day: (day in blocked_dates) for day in _date_range(start_date, end_date)}


def is_tool_available(db: Session, tool_id: UUID, start_date: date, end_date: date) -> bool:
    """True si AUCUNE date de la plage n'est bloquée pour cet outil.

    Réutilisée telle quelle en Phase 4 pour valider une demande de
    réservation — ne pas dupliquer cette logique ailleurs.
    """
    blocked_count = (
        db.query(AvailabilitySlot)
        .filter(
            AvailabilitySlot.tool_id == tool_id,
            AvailabilitySlot.date >= start_date,
            AvailabilitySlot.date <= end_date,
            AvailabilitySlot.is_blocked.is_(True),
        )
        .count()
    )
    return blocked_count == 0
