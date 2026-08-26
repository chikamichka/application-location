def test_register_returns_201_and_user_profile(client, unique_email):
    response = client.post(
        "/auth/register",
        json={
            "email": unique_email,
            "password": "motdepasse123",
            "first_name": "Marie",
            "last_name": "Tremblay",
            "city": "Montréal",
        },
    )
    assert response.status_code == 201
    body = response.json()
    assert body["email"] == unique_email
    assert body["identity_status"] == "not_started"
    assert "hashed_password" not in body  # jamais exposé dans la réponse


def test_register_duplicate_email_returns_409_in_french_by_default(client, unique_email):
    payload = {
        "email": unique_email,
        "password": "motdepasse123",
        "first_name": "A",
        "last_name": "B",
        "city": "Québec",
    }
    client.post("/auth/register", json=payload)
    response = client.post("/auth/register", json=payload)

    assert response.status_code == 409
    assert response.json()["detail"] == "Cet email est déjà utilisé."


def test_register_duplicate_email_returns_409_in_english_when_requested(client, unique_email):
    payload = {
        "email": unique_email,
        "password": "motdepasse123",
        "first_name": "A",
        "last_name": "B",
        "city": "Québec",
    }
    client.post("/auth/register", json=payload)
    response = client.post(
        "/auth/register", json=payload, headers={"Accept-Language": "en-US"}
    )

    assert response.status_code == 409
    assert response.json()["detail"] == "This email is already in use."


def test_login_returns_access_and_refresh_tokens(client, registered_user):
    response = client.post(
        "/auth/login",
        json={"email": registered_user["email"], "password": registered_user["password"]},
    )
    assert response.status_code == 200
    body = response.json()
    assert body["access_token"]
    assert body["refresh_token"]
    assert body["token_type"] == "bearer"


def test_login_wrong_password_returns_401(client, registered_user):
    response = client.post(
        "/auth/login",
        json={"email": registered_user["email"], "password": "mauvais-mot-de-passe"},
    )
    assert response.status_code == 401


def test_refresh_returns_new_access_token(client, registered_user):
    response = client.post(
        "/auth/refresh", json={"refresh_token": registered_user["refresh_token"]}
    )
    assert response.status_code == 200
    assert response.json()["access_token"]


def test_refresh_rejects_an_access_token(client, registered_user):
    """Un access token ne doit jamais être accepté comme refresh token."""
    response = client.post(
        "/auth/refresh", json={"refresh_token": registered_user["access_token"]}
    )
    assert response.status_code == 401
