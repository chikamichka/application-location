from fastapi import APIRouter, Depends, HTTPException, status
from fastapi.responses import StreamingResponse
from sqlalchemy.orm import Session

from app.api.deps import get_optional_current_user
from app.core.i18n import get_locale, translate
from app.core.storage import StorageError, StorageObjectNotFound, get_object_stream
from app.db.session import get_db
from app.models.tool import TOOL_STATUS_PUBLISHED, Tool
from app.models.tool_photo import ToolPhoto
from app.models.user import User

router = APIRouter(tags=["media"])


@router.get("/media/{storage_key:path}")
def get_media(
    storage_key: str,
    db: Session = Depends(get_db),
    current_user: User | None = Depends(get_optional_current_user),
    locale: str = Depends(get_locale),
) -> StreamingResponse:
    photo = db.query(ToolPhoto).filter(ToolPhoto.storage_key == storage_key).first()
    if photo is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=translate("media.not_found", locale),
        )

    tool = db.get(Tool, photo.tool_id)
    if tool is None or tool.status != TOOL_STATUS_PUBLISHED:
        if current_user is None or tool is None or tool.owner_id != current_user.id:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=translate("media.not_found", locale),
            )

    try:
        obj = get_object_stream(storage_key)
    except StorageObjectNotFound as exc:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=translate("media.not_found", locale),
        ) from exc
    except StorageError as exc:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=translate("media.not_found", locale),
        ) from exc

    content_type = obj.get("ContentType", "application/octet-stream")
    return StreamingResponse(obj["Body"], media_type=content_type)
