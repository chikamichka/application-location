import uuid
from datetime import date

from app.services.availability import is_tool_available


def _auth(user: dict) -> dict:
    return {"Authorization": f"Bearer {user['access_token']}"}


def test_owner_can_block_dates(client, registered_user, create_tool):
    tool = create_tool(registered_user)
    response = client.post(
        f"/tools/{tool['id']}/availability",
        json={"start_date": "2027-01-10", "end_date": "2027-01-12", "is_blocked": True},
        headers=_auth(registered_user),
    )
    assert response.status_code == 204


def test_non_owner_cannot_block_dates(client, registered_user, second_registered_user, create_tool):
    tool = create_tool(registered_user)
    response = client.post(
        f"/tools/{tool['id']}/availability",
        json={"start_date": "2027-01-10", "end_date": "2027-01-12", "is_blocked": True},
        headers=_auth(second_registered_user),
    )
    assert response.status_code == 403


def test_get_availability_reflects_blocked_dates(client, registered_user, create_tool):
    tool = create_tool(registered_user)
    client.post(
        f"/tools/{tool['id']}/availability",
        json={"start_date": "2027-02-05", "end_date": "2027-02-07", "is_blocked": True},
        headers=_auth(registered_user),
    )

    response = client.get(
        f"/tools/{tool['id']}/availability", params={"from": "2027-02-04", "to": "2027-02-08"}
    )
    assert response.status_code == 200
    days = {d["date"]: d["is_blocked"] for d in response.json()["days"]}
    assert days["2027-02-04"] is False
    assert days["2027-02-05"] is True
    assert days["2027-02-06"] is True
    assert days["2027-02-07"] is True
    assert days["2027-02-08"] is False


def test_unblocking_dates_makes_them_available_again(client, registered_user, create_tool):
    tool = create_tool(registered_user)
    client.post(
        f"/tools/{tool['id']}/availability",
        json={"start_date": "2027-03-01", "end_date": "2027-03-03", "is_blocked": True},
        headers=_auth(registered_user),
    )
    client.post(
        f"/tools/{tool['id']}/availability",
        json={"start_date": "2027-03-02", "end_date": "2027-03-02", "is_blocked": False},
        headers=_auth(registered_user),
    )

    response = client.get(
        f"/tools/{tool['id']}/availability", params={"from": "2027-03-01", "to": "2027-03-03"}
    )
    days = {d["date"]: d["is_blocked"] for d in response.json()["days"]}
    assert days["2027-03-01"] is True
    assert days["2027-03-02"] is False  # débloqué
    assert days["2027-03-03"] is True


def test_is_tool_available_service_directly(client, registered_user, create_tool, db_session):
    """Test unitaire du service lui-même — c'est cette fonction exacte qui
    sera réutilisée en Phase 4 pour valider les réservations."""
    tool = create_tool(registered_user)
    client.post(
        f"/tools/{tool['id']}/availability",
        json={"start_date": "2027-04-10", "end_date": "2027-04-12", "is_blocked": True},
        headers=_auth(registered_user),
    )

    tool_id = uuid.UUID(tool["id"])
    # Chevauche une date bloquée -> indisponible
    assert is_tool_available(db_session, tool_id, date(2027, 4, 9), date(2027, 4, 10)) is False
    # Plage entièrement en dehors des dates bloquées -> disponible
    assert is_tool_available(db_session, tool_id, date(2027, 4, 20), date(2027, 4, 22)) is True
