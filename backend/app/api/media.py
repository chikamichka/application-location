from fastapi import APIRouter, Depends, HTTPException, status
from fastapi.responses import StreamingResponse

from app.core.i18n import get_locale, translate
from app.core.storage import StorageError, StorageObjectNotFound, get_object_stream

router = APIRouter(tags=["media"])


@router.get("/media/{storage_key:path}")
def get_media(storage_key: str, locale: str = Depends(get_locale)) -> StreamingResponse:
    """Stream le contenu d'un objet du bucket, en le faisant transiter par
    l'API plutôt que par une URL pointant directement vers MinIO — voir
    app/core/storage.py pour l'explication complète de cette décision
    (résout un bug réel de Phase 2 : host de stockage injoignable depuis
    l'émulateur Android / un navigateur externe au réseau Docker)."""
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
