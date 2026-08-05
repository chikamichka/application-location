from fastapi import APIRouter

router = APIRouter()


@router.get("/health")
def health_check() -> dict[str, str]:
    """Endpoint minimal pour valider que l'API répond.

    Ne touche pas la base de données volontairement à ce stade :
    l'objectif de la Phase 0 est de valider que l'API tourne et
    répond, pas encore d'exercer la couche DB via ce endpoint.
    """
    return {"status": "ok"}
