"""Tests des photos d'annonces — le stockage (MinIO) est MOCKÉ ici.

Comme pour Stripe en Phase 1 : `moto` n'intercepte pas les appels avec un
`endpoint_url` personnalisé (MinIO n'est pas un vrai endpoint AWS), donc on
mocke directement nos fonctions `upload_file`/`delete_file`/`get_presigned_url`
plutôt que la couche réseau. Le vrai test contre un MinIO réel se fait sur la
machine de l'utilisateur (voir résumé de fin de phase).
"""

import io
from unittest.mock import patch

from app.core.config import settings


def _auth(user: dict) -> dict:
    return {"Authorization": f"Bearer {user['access_token']}"}


def _fake_image_file(name: str = "photo.jpg"):
    return {"file": (name, io.BytesIO(b"fake-image-bytes"), "image/jpeg")}


def test_upload_photo_by_owner_succeeds(client, registered_user, create_tool):
    tool = create_tool(registered_user)

    with (
        patch("app.api.tool_photos.upload_file") as mock_upload,
        patch("app.core.storage.get_presigned_url", return_value="https://fake-url/photo.jpg"),
    ):
        response = client.post(
            f"/tools/{tool['id']}/photos",
            files=_fake_image_file(),
            headers=_auth(registered_user),
        )

    assert response.status_code == 201, response.text
    body = response.json()
    assert body["position"] == 0
    assert body["url"] == "https://fake-url/photo.jpg"
    mock_upload.assert_called_once()


def test_upload_photo_by_non_owner_returns_403(
    client, registered_user, second_registered_user, create_tool
):
    tool = create_tool(registered_user)

    with patch("app.api.tool_photos.upload_file"):
        response = client.post(
            f"/tools/{tool['id']}/photos",
            files=_fake_image_file(),
            headers=_auth(second_registered_user),
        )
    assert response.status_code == 403


def test_upload_rejects_non_image_content_type(client, registered_user, create_tool):
    tool = create_tool(registered_user)
    response = client.post(
        f"/tools/{tool['id']}/photos",
        files={"file": ("doc.pdf", io.BytesIO(b"not-an-image"), "application/pdf")},
        headers=_auth(registered_user),
    )
    assert response.status_code == 400


def test_upload_enforces_max_photos_limit(client, registered_user, create_tool, monkeypatch):
    monkeypatch.setattr(settings, "max_photos_per_tool", 1)
    tool = create_tool(registered_user)

    with (
        patch("app.api.tool_photos.upload_file"),
        patch("app.core.storage.get_presigned_url", return_value="https://fake-url/photo.jpg"),
    ):
        first = client.post(
            f"/tools/{tool['id']}/photos",
            files=_fake_image_file("a.jpg"),
            headers=_auth(registered_user),
        )
        second = client.post(
            f"/tools/{tool['id']}/photos",
            files=_fake_image_file("b.jpg"),
            headers=_auth(registered_user),
        )

    assert first.status_code == 201
    assert second.status_code == 400


def test_delete_photo_by_owner_succeeds(client, registered_user, create_tool):
    tool = create_tool(registered_user)

    with (
        patch("app.api.tool_photos.upload_file"),
        patch("app.core.storage.get_presigned_url", return_value="https://fake-url/photo.jpg"),
    ):
        upload_response = client.post(
            f"/tools/{tool['id']}/photos",
            files=_fake_image_file(),
            headers=_auth(registered_user),
        )
    photo_id = upload_response.json()["id"]

    with patch("app.api.tool_photos.delete_file") as mock_delete:
        delete_response = client.delete(
            f"/tools/{tool['id']}/photos/{photo_id}", headers=_auth(registered_user)
        )

    assert delete_response.status_code == 204
    mock_delete.assert_called_once()

    get_response = client.get(f"/tools/{tool['id']}")
    assert get_response.json()["photos"] == []


def test_delete_photo_by_non_owner_returns_403(
    client, registered_user, second_registered_user, create_tool
):
    tool = create_tool(registered_user)

    with (
        patch("app.api.tool_photos.upload_file"),
        patch("app.core.storage.get_presigned_url", return_value="https://fake-url/photo.jpg"),
    ):
        upload_response = client.post(
            f"/tools/{tool['id']}/photos",
            files=_fake_image_file(),
            headers=_auth(registered_user),
        )
    photo_id = upload_response.json()["id"]

    response = client.delete(
        f"/tools/{tool['id']}/photos/{photo_id}", headers=_auth(second_registered_user)
    )
    assert response.status_code == 403


def test_get_tool_includes_uploaded_photos(client, registered_user, create_tool):
    tool = create_tool(registered_user)

    with (
        patch("app.api.tool_photos.upload_file"),
        patch("app.core.storage.get_presigned_url", return_value="https://fake-url/photo.jpg"),
    ):
        client.post(
            f"/tools/{tool['id']}/photos",
            files=_fake_image_file(),
            headers=_auth(registered_user),
        )
        response = client.get(f"/tools/{tool['id']}")

    photos = response.json()["photos"]
    assert len(photos) == 1
    assert photos[0]["url"] == "https://fake-url/photo.jpg"
