import stripe
from fastapi import APIRouter, Depends, HTTPException, Request, status
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.i18n import get_locale, translate
from app.db.session import get_db
from app.models.identity_verification import IdentityVerification
from app.models.user import IdentityStatus, User

router = APIRouter(prefix="/webhooks", tags=["webhooks"])

# Correspondance statut Stripe Identity -> identity_status interne.
#
# Point important (bug corrigé après revue) : `requires_input` est le statut
# initial d'une session fraîchement créée (avant même que l'utilisateur ait
# soumis quoi que ce soit), PAS un signal d'échec en soi. Stripe réutilise ce
# même statut après une tentative ratée, mais dans ce cas la session porte un
# `last_error`. On distingue donc les deux :
#   - requires_input SANS last_error -> en attente d'action -> "pending"
#   - requires_input AVEC last_error -> tentative échouée, doit refaire -> "rejected"
#   - canceled -> échec définitif -> "rejected"
#   - processing / verified -> inchangés
_TERMINAL_STATUS_MAP = {
    "verified": IdentityStatus.VERIFIED,
    "canceled": IdentityStatus.REJECTED,
    "processing": IdentityStatus.PENDING,
}


def _resolve_identity_status(session_object: dict) -> IdentityStatus:
    stripe_status = session_object.get("status", "processing")

    if stripe_status == "requires_input":
        has_failed_attempt = session_object.get("last_error") is not None
        return IdentityStatus.REJECTED if has_failed_attempt else IdentityStatus.PENDING

    return _TERMINAL_STATUS_MAP.get(stripe_status, IdentityStatus.PENDING)


@router.post("/stripe-identity", status_code=status.HTTP_200_OK)
async def stripe_identity_webhook(
    request: Request,
    db: Session = Depends(get_db),
    locale: str = Depends(get_locale),
) -> dict[str, bool]:
    payload = await request.body()
    sig_header = request.headers.get("stripe-signature")

    # Ne jamais faire confiance à un webhook non signé (exigence explicite du brief).
    try:
        event = stripe.Webhook.construct_event(
            payload, sig_header, settings.stripe_identity_webhook_secret
        )
    except (ValueError, stripe.error.SignatureVerificationError) as exc:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=translate("kyc.webhook_invalid_signature", locale),
        ) from exc

    session_object = event["data"]["object"]
    session_id = session_object["id"]
    stripe_status = session_object.get("status", "processing")

    verification = (
        db.query(IdentityVerification)
        .filter(IdentityVerification.provider_verification_id == session_id)
        .first()
    )

    # Si la session n'a pas été créée via /kyc/start (ne devrait pas arriver
    # en usage normal), on l'ignore proprement plutôt que de planter — Stripe
    # réessaiera sinon indéfiniment un événement qu'on ne peut pas rattacher.
    if verification is None:
        return {"received": True}

    verification.status = stripe_status
    db.add(verification)

    new_identity_status = _resolve_identity_status(session_object)
    user = db.get(User, verification.user_id)
    if user is not None:
        user.identity_status = new_identity_status
        db.add(user)

    db.commit()

    return {"received": True}
