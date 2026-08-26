"""Tests du flux KYC (Stripe Identity) — Stripe est entièrement MOCKÉ ici.

Ce sandbox n'a pas d'accès réseau à api.stripe.com : ces tests valident donc
la logique de notre code (routing, mapping de statut, mise à jour DB,
vérification de signature) mais PAS une vraie intégration bout-en-bout avec
Stripe. Un test manuel avec de vraies clés + `stripe listen` / le simulateur
d'événements du dashboard reste nécessaire côté utilisateur (voir résumé de
fin de phase).
"""

from types import SimpleNamespace
from unittest.mock import patch

import stripe

from app.db.session import SessionLocal
from app.models.identity_verification import IdentityVerification


def _fake_verification_session(session_id="vs_test_123", status="requires_input"):
    return SimpleNamespace(
        id=session_id,
        client_secret="secret_test_abc",
        status=status,
    )


def test_kyc_start_requires_authentication(client):
    response = client.post("/kyc/start")
    assert response.status_code == 401


def test_kyc_start_creates_session_and_sets_pending_status(client, registered_user):
    with patch(
        "stripe.identity.VerificationSession.create",
        return_value=_fake_verification_session(),
    ):
        response = client.post(
            "/kyc/start",
            headers={"Authorization": f"Bearer {registered_user['access_token']}"},
        )

    assert response.status_code == 200
    body = response.json()
    assert body["verification_session_id"] == "vs_test_123"
    assert body["client_secret"] == "secret_test_abc"

    # L'utilisateur passe en "pending"
    me = client.get(
        "/users/me", headers={"Authorization": f"Bearer {registered_user['access_token']}"}
    )
    assert me.json()["identity_status"] == "pending"

    # Une ligne identity_verifications a bien été créée
    db = SessionLocal()
    try:
        verification = (
            db.query(IdentityVerification)
            .filter(IdentityVerification.provider_verification_id == "vs_test_123")
            .first()
        )
        assert verification is not None
        assert verification.provider == "stripe_identity"
    finally:
        db.close()


def test_kyc_start_returns_502_when_stripe_errors(client, registered_user):
    with patch(
        "stripe.identity.VerificationSession.create",
        side_effect=stripe.error.StripeError("boom"),
    ):
        response = client.post(
            "/kyc/start",
            headers={"Authorization": f"Bearer {registered_user['access_token']}"},
        )
    assert response.status_code == 502


def test_webhook_rejects_invalid_signature(client):
    with patch(
        "stripe.Webhook.construct_event",
        side_effect=stripe.error.SignatureVerificationError("bad sig", "sig_header"),
    ):
        response = client.post(
            "/webhooks/stripe-identity",
            content=b'{"fake": "payload"}',
            headers={"stripe-signature": "invalid"},
        )
    assert response.status_code == 400


def test_webhook_updates_identity_status_to_verified(client, registered_user):
    # Étape 1 : démarrer une session KYC pour créer la ligne identity_verifications
    with patch(
        "stripe.identity.VerificationSession.create",
        return_value=_fake_verification_session(session_id="vs_webhook_test"),
    ):
        client.post(
            "/kyc/start",
            headers={"Authorization": f"Bearer {registered_user['access_token']}"},
        )

    # Étape 2 : simuler l'événement webhook "verified" pour cette même session
    fake_event = {
        "type": "identity.verification_session.verified",
        "data": {"object": {"id": "vs_webhook_test", "status": "verified"}},
    }
    with patch("stripe.Webhook.construct_event", return_value=fake_event):
        response = client.post(
            "/webhooks/stripe-identity",
            content=b'{"irrelevant": "car construct_event est mocke"}',
            headers={"stripe-signature": "whatever-since-mocked"},
        )

    assert response.status_code == 200

    me = client.get(
        "/users/me", headers={"Authorization": f"Bearer {registered_user['access_token']}"}
    )
    assert me.json()["identity_status"] == "verified"


def test_webhook_requires_input_without_error_stays_pending(client, registered_user):
    """Cas exact du bug corrigé après revue : l'événement `created` arrive avec
    le statut `requires_input` AVANT que l'utilisateur ait rien soumis — ça ne
    doit surtout pas être traité comme un rejet."""
    with patch(
        "stripe.identity.VerificationSession.create",
        return_value=_fake_verification_session(session_id="vs_fresh_session"),
    ):
        client.post(
            "/kyc/start",
            headers={"Authorization": f"Bearer {registered_user['access_token']}"},
        )

    fake_event = {
        "type": "identity.verification_session.created",
        "data": {
            "object": {
                "id": "vs_fresh_session",
                "status": "requires_input",
                "last_error": None,
            }
        },
    }
    with patch("stripe.Webhook.construct_event", return_value=fake_event):
        response = client.post(
            "/webhooks/stripe-identity",
            content=b"{}",
            headers={"stripe-signature": "whatever-since-mocked"},
        )
    assert response.status_code == 200

    me = client.get(
        "/users/me", headers={"Authorization": f"Bearer {registered_user['access_token']}"}
    )
    assert me.json()["identity_status"] == "pending"


def test_webhook_requires_input_with_last_error_is_rejected(client, registered_user):
    """`requires_input` APRÈS une tentative ratée (last_error présent) doit,
    lui, être traité comme un rejet — contrairement au cas ci-dessus."""
    with patch(
        "stripe.identity.VerificationSession.create",
        return_value=_fake_verification_session(session_id="vs_failed_attempt"),
    ):
        client.post(
            "/kyc/start",
            headers={"Authorization": f"Bearer {registered_user['access_token']}"},
        )

    fake_event = {
        "type": "identity.verification_session.requires_input",
        "data": {
            "object": {
                "id": "vs_failed_attempt",
                "status": "requires_input",
                "last_error": {"code": "document_unverified_other", "reason": "..."},
            }
        },
    }
    with patch("stripe.Webhook.construct_event", return_value=fake_event):
        response = client.post(
            "/webhooks/stripe-identity",
            content=b"{}",
            headers={"stripe-signature": "whatever-since-mocked"},
        )
    assert response.status_code == 200

    me = client.get(
        "/users/me", headers={"Authorization": f"Bearer {registered_user['access_token']}"}
    )
    assert me.json()["identity_status"] == "rejected"


def test_webhook_canceled_is_rejected(client, registered_user):
    with patch(
        "stripe.identity.VerificationSession.create",
        return_value=_fake_verification_session(session_id="vs_canceled_session"),
    ):
        client.post(
            "/kyc/start",
            headers={"Authorization": f"Bearer {registered_user['access_token']}"},
        )

    fake_event = {
        "type": "identity.verification_session.canceled",
        "data": {"object": {"id": "vs_canceled_session", "status": "canceled"}},
    }
    with patch("stripe.Webhook.construct_event", return_value=fake_event):
        response = client.post(
            "/webhooks/stripe-identity",
            content=b"{}",
            headers={"stripe-signature": "whatever-since-mocked"},
        )
    assert response.status_code == 200

    me = client.get(
        "/users/me", headers={"Authorization": f"Bearer {registered_user['access_token']}"}
    )
    assert me.json()["identity_status"] == "rejected"


def test_webhook_ignores_unknown_session_id_without_erroring(client):
    """Une session qu'on ne connaît pas ne doit jamais faire planter le webhook
    (Stripe réessaierait indéfiniment sinon) — on renvoie 200 et on ignore."""
    fake_event = {
        "type": "identity.verification_session.verified",
        "data": {"object": {"id": "vs_inconnu_de_nous", "status": "verified"}},
    }
    with patch("stripe.Webhook.construct_event", return_value=fake_event):
        response = client.post(
            "/webhooks/stripe-identity",
            content=b'{}',
            headers={"stripe-signature": "whatever-since-mocked"},
        )
    assert response.status_code == 200
