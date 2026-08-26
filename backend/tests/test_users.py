def test_get_me_returns_profile(client, registered_user):
    response = client.get(
        "/users/me", headers={"Authorization": f"Bearer {registered_user['access_token']}"}
    )
    assert response.status_code == 200
    assert response.json()["email"] == registered_user["email"]


def test_get_me_without_token_returns_401(client):
    response = client.get("/users/me")
    assert response.status_code == 401


def test_get_me_with_garbage_token_returns_401(client):
    response = client.get("/users/me", headers={"Authorization": "Bearer not-a-real-token"})
    assert response.status_code == 401


def test_patch_me_updates_allowed_fields_only(client, registered_user):
    response = client.patch(
        "/users/me",
        headers={"Authorization": f"Bearer {registered_user['access_token']}"},
        json={"city": "Québec", "phone": "4185551234"},
    )
    assert response.status_code == 200
    body = response.json()
    assert body["city"] == "Québec"
    assert body["phone"] == "4185551234"
    assert body["email"] == registered_user["email"]  # inchangé


def test_patch_me_partial_update_leaves_other_fields_untouched(client, registered_user):
    response = client.patch(
        "/users/me",
        headers={"Authorization": f"Bearer {registered_user['access_token']}"},
        json={"phone": "4185550000"},
    )
    assert response.status_code == 200
    body = response.json()
    assert body["phone"] == "4185550000"
    assert body["first_name"] == "Test"  # posé par la fixture, non touché ici
