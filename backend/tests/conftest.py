import uuid

import pytest
from fastapi.testclient import TestClient

from app.main import app


@pytest.fixture()
def client():
    with TestClient(app) as c:
        yield c


@pytest.fixture()
def unique_email():
    return f"test-{uuid.uuid4().hex[:12]}@example.com"


@pytest.fixture()
def registered_user(client, unique_email):
    """Crée un utilisateur et renvoie (email, password, access_token, refresh_token)."""
    password = "motdepasse123"
    client.post(
        "/auth/register",
        json={
            "email": unique_email,
            "password": password,
            "first_name": "Test",
            "last_name": "User",
            "city": "Montréal",
        },
    )
    login_response = client.post(
        "/auth/login", json={"email": unique_email, "password": password}
    )
    tokens = login_response.json()
    return {
        "email": unique_email,
        "password": password,
        "access_token": tokens["access_token"],
        "refresh_token": tokens["refresh_token"],
    }
