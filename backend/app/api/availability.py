import uuid
from datetime import date

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.api.tools import get_owned_tool_or_403
from app.core.i18n import get_locale, translate
from app.db.session import get_db
from app.models.tool import Tool
from app.models.user import User
from app.schemas.availability import (
    AvailabilityDay,
    AvailabilityResponse,
    AvailabilityUpdateRequest,
)
from app.services.availability import get_availability, set_availability

router = APIRouter(prefix="/tools", tags=["availability"])


@router.post("/{tool_id}/availability", status_code=status.HTTP_204_NO_CONTENT)
def update_tool_availability(
    tool_id: uuid.UUID,
    payload: AvailabilityUpdateRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    locale: str = Depends(get_locale),
) -> None:
    get_owned_tool_or_403(db, tool_id, current_user, locale)
    set_availability(db, tool_id, payload.start_date, payload.end_date, payload.is_blocked)


@router.get("/{tool_id}/availability", response_model=AvailabilityResponse)
def read_tool_availability(
    tool_id: uuid.UUID,
    date_from: date = Query(alias="from"),
    date_to: date = Query(alias="to"),
    db: Session = Depends(get_db),
    locale: str = Depends(get_locale),
) -> AvailabilityResponse:
    if db.get(Tool, tool_id) is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=translate("tools.not_found", locale),
        )
    if date_to < date_from:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="`to` doit être postérieure ou égale à `from`.",
        )

    availability_map = get_availability(db, tool_id, date_from, date_to)
    days = [
        AvailabilityDay(date=day, is_blocked=is_blocked)
        for day, is_blocked in sorted(availability_map.items())
    ]
    return AvailabilityResponse(days=days)
