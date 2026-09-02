import uuid

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, event
from sqlalchemy.orm import sessionmaker

from app.core.config import settings
from app.db.session import get_db
from app.main import app

_engine = create_engine(settings.database_url)
_TestingSessionLocal = sessionmaker(bind=_engine)


@pytest.fixture()
def db_session():
    """Isolation par test : chaque test tourne dans une transaction propre,
    annulée (`rollback`) à la fin — sans ça, les données créées par un test
    (ex. une annonce) restent visibles des tests suivants qui font une
    recherche globale, ce qui produit des faux positifs/négatifs difficiles
    à diagnostiquer. Pattern standard SQLAlchemy ("Joining a Session into an
    External Transaction") : une SAVEPOINT est relancée après chaque
    `commit()` applicatif, pour que le rollback final annule tout, y compris
    ce que le code de l'app a "commité" pendant le test.
    """
    connection = _engine.connect()
    outer_transaction = connection.begin()
    session = _TestingSessionLocal(bind=connection)

    nested = connection.begin_nested()

    @event.listens_for(session, "after_transaction_end")
    def _restart_savepoint(sess, trans):
        nonlocal nested
        if not nested.is_active:
            nested = connection.begin_nested()

    yield session

    session.close()
    outer_transaction.rollback()
    connection.close()


@pytest.fixture()
def client(db_session):
    def _override_get_db():
        yield db_session

    app.dependency_overrides[get_db] = _override_get_db
    with TestClient(app) as c:
        yield c
    app.dependency_overrides.clear()


@pytest.fixture()
def unique_email():
    return f"test-{uuid.uuid4().hex[:12]}@example.com"


def _register_and_login(client) -> dict:
    email = f"test-{uuid.uuid4().hex[:12]}@example.com"
    password = "motdepasse123"
    client.post(
        "/auth/register",
        json={
            "email": email,
            "password": password,
            "first_name": "Test",
            "last_name": "User",
            "city": "Montréal",
        },
    )
    login_response = client.post("/auth/login", json={"email": email, "password": password})
    tokens = login_response.json()
    return {
        "email": email,
        "password": password,
        "access_token": tokens["access_token"],
        "refresh_token": tokens["refresh_token"],
    }


@pytest.fixture()
def registered_user(client, unique_email):
    """Crée un utilisateur et renvoie (email, password, access_token, refresh_token)."""
    return _register_and_login(client)


@pytest.fixture()
def second_registered_user(client):
    """Un deuxième utilisateur distinct, pour les tests de règles de propriété
    (ex. utilisateur B ne doit pas pouvoir modifier l'annonce de l'utilisateur A)."""
    return _register_and_login(client)


def _auth_headers(user: dict) -> dict:
    return {"Authorization": f"Bearer {user['access_token']}"}


@pytest.fixture()
def create_tool(client):
    """Factory : crée une annonce pour l'utilisateur donné, renvoie le JSON complet."""

    def _create(owner: dict, **overrides) -> dict:
        payload = {
            "title": "Perceuse Bosch",
            "description": "Perceuse sans fil, bon état",
            "category": "bricolage",
            "price_per_day": 10.0,
            "deposit_amount": 50.0,
            "city": "Montréal",
            "latitude": 45.5019,
            "longitude": -73.5674,
        }
        payload.update(overrides)
        response = client.post("/tools", json=payload, headers=_auth_headers(owner))
        assert response.status_code == 201, response.text
        return response.json()

    return _create
