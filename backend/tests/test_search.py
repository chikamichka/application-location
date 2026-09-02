def _auth(user: dict) -> dict:
    return {"Authorization": f"Bearer {user['access_token']}"}


def test_search_excludes_drafts(client, registered_user, create_tool):
    create_tool(registered_user, title="Publiée", status="published")
    create_tool(registered_user, title="Brouillon", status="draft")

    response = client.get("/tools/search")
    titles = [t["title"] for t in response.json()]
    assert "Publiée" in titles
    assert "Brouillon" not in titles


def test_search_excludes_deleted_tools(client, registered_user, create_tool):
    tool = create_tool(registered_user, title="À supprimer")
    client.delete(f"/tools/{tool['id']}", headers=_auth(registered_user))

    response = client.get("/tools/search")
    titles = [t["title"] for t in response.json()]
    assert "À supprimer" not in titles


def test_search_keyword_filters_title_and_description(client, registered_user, create_tool):
    create_tool(registered_user, title="Perceuse Bosch", description="Sans fil")
    create_tool(registered_user, title="Tondeuse à gazon", description="Électrique, silencieuse")

    response = client.get("/tools/search", params={"keyword": "perceuse"})
    titles = [t["title"] for t in response.json()]
    assert titles == ["Perceuse Bosch"]


def test_search_category_filter(client, registered_user, create_tool):
    create_tool(registered_user, title="Perceuse", category="bricolage")
    create_tool(registered_user, title="Tondeuse", category="jardinage")

    response = client.get("/tools/search", params={"category": "jardinage"})
    titles = [t["title"] for t in response.json()]
    assert titles == ["Tondeuse"]


def test_search_date_range_excludes_unavailable_tools(client, registered_user, create_tool):
    create_tool(registered_user, title="Disponible")
    blocked_tool = create_tool(registered_user, title="Bloquée")

    client.post(
        f"/tools/{blocked_tool['id']}/availability",
        json={"start_date": "2027-06-01", "end_date": "2027-06-05", "is_blocked": True},
        headers=_auth(registered_user),
    )

    response = client.get(
        "/tools/search", params={"from": "2027-06-02", "to": "2027-06-03"}
    )
    titles = [t["title"] for t in response.json()]
    assert "Disponible" in titles
    assert "Bloquée" not in titles


def test_search_requires_date_range_params_together(client, registered_user, create_tool):
    create_tool(registered_user)
    response = client.get("/tools/search", params={"from": "2027-06-02"})
    assert response.status_code == 400


def test_search_radius_filters_by_known_distance(client, registered_user, create_tool):
    # Montréal
    create_tool(registered_user, title="À Montréal", latitude=45.5019, longitude=-73.5674)
    # Québec (~233 km de Montréal)
    create_tool(registered_user, title="À Québec", latitude=46.8139, longitude=-71.2082)

    # Rayon serré (50 km) : seul l'outil à Montréal doit sortir
    tight_response = client.get(
        "/tools/search",
        params={"lat": 45.5019, "lng": -73.5674, "radius_km": 50},
    )
    tight_titles = [t["title"] for t in tight_response.json()]
    assert "À Montréal" in tight_titles
    assert "À Québec" not in tight_titles

    # Rayon large (300 km) : les deux doivent sortir, triés par distance croissante
    wide_response = client.get(
        "/tools/search",
        params={"lat": 45.5019, "lng": -73.5674, "radius_km": 300},
    )
    wide_results = wide_response.json()
    wide_titles = [t["title"] for t in wide_results]
    assert wide_titles == ["À Montréal", "À Québec"]  # trié par distance croissante
    assert wide_results[0]["distance_km"] < wide_results[1]["distance_km"]


def test_search_requires_geo_params_together(client, registered_user, create_tool):
    create_tool(registered_user)
    response = client.get("/tools/search", params={"lat": 45.5, "lng": -73.5})
    assert response.status_code == 400
