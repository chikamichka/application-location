import uuid

from fastapi import APIRouter, Depends, File, HTTPException, UploadFile, status
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.api.tools import get_owned_tool_or_403
from app.core.config import settings
from app.core.i18n import get_locale, translate
from app.core.storage import StorageError, build_storage_key, delete_file, upload_file
from app.db.session import get_db
from app.models.tool_photo import ToolPhoto
from app.models.user import User
from app.schemas.tool_photo import ToolPhotoResponse

router = APIRouter(prefix="/tools", tags=["tool-photos"])


@router.post(
    "/{tool_id}/photos",
    response_model=ToolPhotoResponse,
    status_code=status.HTTP_201_CREATED,
)
def upload_tool_photo(
    tool_id: uuid.UUID,
    file: UploadFile = File(...),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    locale: str = Depends(get_locale),
) -> ToolPhotoResponse:
    from app.core.storage import get_presigned_url  # import tardif : évite un cycle

    tool = get_owned_tool_or_403(db, tool_id, current_user, locale)

    if not file.content_type or not file.content_type.startswith("image/"):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=translate("photos.invalid_file", locale),
        )

    existing_count = db.query(ToolPhoto).filter(ToolPhoto.tool_id == tool.id).count()
    if existing_count >= settings.max_photos_per_tool:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=translate("photos.limit_reached", locale),
        )

    file_bytes = file.file.read()
    storage_key = build_storage_key(tool.id, file.filename or "photo")

    try:
        upload_file(storage_key, file_bytes, file.content_type)
    except StorageError as exc:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=translate("photos.upload_failed", locale),
        ) from exc

    photo = ToolPhoto(tool_id=tool.id, storage_key=storage_key, position=existing_count)
    db.add(photo)
    db.commit()
    db.refresh(photo)

    return ToolPhotoResponse(
        id=photo.id,
        position=photo.position,
        created_at=photo.created_at,
        url=get_presigned_url(photo.storage_key),
    )


@router.delete("/{tool_id}/photos/{photo_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_tool_photo(
    tool_id: uuid.UUID,
    photo_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    locale: str = Depends(get_locale),
) -> None:
    tool = get_owned_tool_or_403(db, tool_id, current_user, locale)

    photo = (
        db.query(ToolPhoto)
        .filter(ToolPhoto.id == photo_id, ToolPhoto.tool_id == tool.id)
        .first()
    )
    if photo is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=translate("photos.not_found", locale),
        )

    try:
        delete_file(photo.storage_key)
    except StorageError as exc:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=translate("photos.upload_failed", locale),
        ) from exc

    db.delete(photo)
    db.commit()
