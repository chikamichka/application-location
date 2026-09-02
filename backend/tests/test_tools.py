def _auth(user: dict) -> dict:
    return {"Authorization": f"Bearer {user['access_token']}"}


def test_create_tool_owner_comes_from_token_not_payload(client, registered_user, create_tool):
    tool = create_tool(registered_user, owner_id="00000000-0000-0000-0000-000000000000")
    # Le champ owner_id du payload (même s'il était accepté par erreur) ne
    # doit jamais influencer la valeur réelle — elle vient du token.
    assert tool["owner_id"] != "00000000-0000-0000-0000-000000000000"


def test_get_tool_is_public_no_auth_required(client, registered_user, create_tool):
    tool = create_tool(registered_user)
    response = client.get(f"/tools/{tool['id']}")
    assert response.status_code == 200
    assert response.json()["title"] == "Perceuse Bosch"


def test_get_tool_not_found_returns_404(client):
    response = client.get("/tools/00000000-0000-0000-0000-000000000000")
    assert response.status_code == 404


def test_patch_tool_by_owner_succeeds(client, registered_user, create_tool):
    tool = create_tool(registered_user)
    response = client.patch(
        f"/tools/{tool['id']}", json={"price_per_day": 15.5}, headers=_auth(registered_user)
    )
    assert response.status_code == 200
    assert response.json()["price_per_day"] == 15.5
    assert response.json()["title"] == "Perceuse Bosch"  # inchangé


def test_patch_tool_by_non_owner_returns_403(
    client, registered_user, second_registered_user, create_tool
):
    tool = create_tool(registered_user)
    response = client.patch(
        f"/tools/{tool['id']}",
        json={"price_per_day": 999},
        headers=_auth(second_registered_user),
    )
    assert response.status_code == 403


def test_delete_tool_by_owner_soft_deletes(client, registered_user, create_tool):
    tool = create_tool(registered_user)
    response = client.delete(f"/tools/{tool['id']}", headers=_auth(registered_user))
    assert response.status_code == 204

    get_response = client.get(f"/tools/{tool['id']}")
    assert get_response.json()["status"] == "deleted"


def test_delete_tool_by_non_owner_returns_403(
    client, registered_user, second_registered_user, create_tool
):
    tool = create_tool(registered_user)
    response = client.delete(f"/tools/{tool['id']}", headers=_auth(second_registered_user))
    assert response.status_code == 403


def test_list_my_tools_only_returns_own_tools(
    client, registered_user, second_registered_user, create_tool
):
    create_tool(registered_user, title="Outil A")
    create_tool(second_registered_user, title="Outil B")

    response = client.get("/tools/mine", headers=_auth(registered_user))
    assert response.status_code == 200
    titles = [t["title"] for t in response.json()]
    assert titles == ["Outil A"]
