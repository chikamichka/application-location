import stripe
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.core.config import settings
from app.core.i18n import get_locale, translate
from app.db.session import get_db
from app.models.identity_verification import IdentityVerification
from app.models.user import IdentityStatus, User
from app.schemas.kyc import KycStartResponse

router = APIRouter(prefix="/kyc", tags=["kyc"])

stripe.api_key = settings.stripe_secret_key


@router.post("/start", response_model=KycStartResponse)
def start_kyc(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    locale: str = Depends(get_locale),
) -> KycStartResponse:
    try:
        session = stripe.identity.VerificationSession.create(
            type="document",
            metadata={"user_id": str(current_user.id)},
        )
    except stripe.error.StripeError as exc:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=translate("kyc.session_creation_failed", locale),
        ) from exc

    verification = IdentityVerification(
        user_id=current_user.id,
        provider="stripe_identity",
        provider_verification_id=session.id,
        status=session.status,
    )
    db.add(verification)

    current_user.identity_status = IdentityStatus.PENDING
    db.add(current_user)

    db.commit()

    return KycStartResponse(
        verification_session_id=session.id,
        client_secret=session.client_secret,
        url=getattr(session, "url", None),
    )
