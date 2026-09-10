import uuid
from datetime import date

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import or_
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.core.i18n import get_locale, translate
from app.db.session import get_db
from app.models.tool import TOOL_STATUS_DELETED, TOOL_STATUS_PUBLISHED, Tool
from app.models.tool_photo import ToolPhoto
from app.models.user import User
from app.schemas.tool import ToolCreate, ToolResponse, ToolSearchResult, ToolUpdate
from app.schemas.tool_photo import ToolPhotoResponse
from app.services.availability import is_tool_available
from app.services.geo import haversine_distance_km

router = APIRouter(prefix="/tools", tags=["tools"])


def build_tool_response(db: Session, tool: Tool) -> ToolResponse:
    """Construit la réponse d'une annonce avec ses photos. `url` est un
    chemin relatif vers /media (voir app/core/storage.py) — le client
    préfixe avec son propre host API. Réutilisé par tous les endpoints qui
    renvoient un ou plusieurs `Tool` (create, get, update, mine, search)."""
    from app.core.storage import build_media_url  # import tardif : évite un cycle

    photos = (
        db.query(ToolPhoto)
        .filter(ToolPhoto.tool_id == tool.id)
        .order_by(ToolPhoto.position)
        .all()
    )
    response = ToolResponse.model_validate(tool)
    response.photos = [
        ToolPhotoResponse(
            id=photo.id,
            position=photo.position,
            created_at=photo.created_at,
            url=build_media_url(photo.storage_key),
        )
        for photo in photos
    ]
    return response


def get_owned_tool_or_403(
    db: Session, tool_id: uuid.UUID, current_user: User, locale: str
) -> Tool:
    """Charge une annonce et vérifie que l'utilisateur connecté en est
    propriétaire — 404 si elle n'existe pas, 403 si elle appartient à
    quelqu'un d'autre. Centralisé ici : PATCH, DELETE et les photos
    partagent exactement cette règle (brief 4.2/4.3)."""
    tool = db.get(Tool, tool_id)
    if tool is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=translate("tools.not_found", locale),
        )
    if tool.owner_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=translate("tools.not_owner", locale),
        )
    return tool


@router.post("", response_model=ToolResponse, status_code=status.HTTP_201_CREATED)
def create_tool(
    payload: ToolCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> ToolResponse:
    # owner_id vient TOUJOURS de l'utilisateur connecté, jamais du payload
    # client (exigence explicite du brief 4.2).
    tool = Tool(**payload.model_dump(), owner_id=current_user.id)
    db.add(tool)
    db.commit()
    db.refresh(tool)
    return build_tool_response(db, tool)


@router.get("/mine", response_model=list[ToolResponse])
def list_my_tools(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[ToolResponse]:
    tools = db.query(Tool).filter(Tool.owner_id == current_user.id).all()
    return [build_tool_response(db, tool) for tool in tools]


@router.get("/search", response_model=list[ToolSearchResult])
def search_tools(
    keyword: str | None = Query(default=None),
    category: str | None = Query(default=None),
    date_from: date | None = Query(default=None, alias="from"),
    date_to: date | None = Query(default=None, alias="to"),
    lat: float | None = Query(default=None, ge=-90, le=90),
    lng: float | None = Query(default=None, ge=-180, le=180),
    radius_km: float | None = Query(default=None, gt=0),
    db: Session = Depends(get_db),
) -> list[ToolSearchResult]:
    # Les brouillons (et annonces supprimées) ne sortent jamais en recherche
    # (brief 4.5) — seul GET /tools/{id} en direct peut encore les afficher.
    query = db.query(Tool).filter(Tool.status == TOOL_STATUS_PUBLISHED)

    if keyword:
        like_pattern = f"%{keyword}%"
        query = query.filter(
            or_(Tool.title.ilike(like_pattern), Tool.description.ilike(like_pattern))
        )
    if category:
        query = query.filter(Tool.category == category)

    tools = query.all()

    if (date_from is None) != (date_to is None):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="`from` et `to` doivent être fournis ensemble.",
        )
    if date_from is not None and date_to is not None:
        tools = [t for t in tools if is_tool_available(db, t.id, date_from, date_to)]

    geo_params = [lat, lng, radius_km]
    if any(p is not None for p in geo_params) and not all(p is not None for p in geo_params):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="`lat`, `lng` et `radius_km` doivent être fournis ensemble.",
        )

    results: list[tuple[Tool, float | None]] = [(t, None) for t in tools]
    if lat is not None and lng is not None and radius_km is not None:
        with_distance = [
            (t, haversine_distance_km(lat, lng, float(t.latitude), float(t.longitude)))
            for t in tools
        ]
        within_radius = [(t, d) for t, d in with_distance if d <= radius_km]
        within_radius.sort(key=lambda pair: pair[1])
        results = within_radius

    responses = []
    for tool, distance_km in results:
        response = ToolSearchResult(**build_tool_response(db, tool).model_dump())
        response.distance_km = distance_km
        responses.append(response)
    return responses


@router.get("/{tool_id}", response_model=ToolResponse)
def get_tool(
    tool_id: uuid.UUID,
    db: Session = Depends(get_db),
    locale: str = Depends(get_locale),
) -> ToolResponse:
    tool = db.get(Tool, tool_id)
    if tool is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=translate("tools.not_found", locale),
        )
    return build_tool_response(db, tool)


@router.patch("/{tool_id}", response_model=ToolResponse)
def update_tool(
    tool_id: uuid.UUID,
    payload: ToolUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    locale: str = Depends(get_locale),
) -> ToolResponse:
    tool = get_owned_tool_or_403(db, tool_id, current_user, locale)

    updates = payload.model_dump(exclude_unset=True)
    for field, value in updates.items():
        setattr(tool, field, value)

    db.add(tool)
    db.commit()
    db.refresh(tool)
    return build_tool_response(db, tool)


@router.delete("/{tool_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_tool(
    tool_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    locale: str = Depends(get_locale),
) -> None:
    # Soft-delete (status = "deleted") plutôt que suppression physique —
    # voir commentaire sur TOOL_STATUS_DELETED dans app/models/tool.py.
    tool = get_owned_tool_or_403(db, tool_id, current_user, locale)
    tool.status = TOOL_STATUS_DELETED
    db.add(tool)
    db.commit()
