import io
from unittest.mock import patch

from app.core.storage import StorageObjectNotFound


def test_get_media_streams_object_content(client):
    fake_body = io.BytesIO(b"fake-image-bytes")
    fake_object = {"Body": fake_body, "ContentType": "image/jpeg"}

    with patch("app.api.media.get_object_stream", return_value=fake_object):
        response = client.get("/media/tools/some-tool-id/some-photo.jpg")

    assert response.status_code == 200
    assert response.headers["content-type"] == "image/jpeg"
    assert response.content == b"fake-image-bytes"


def test_get_media_returns_404_for_missing_key(client):
    with patch(
        "app.api.media.get_object_stream",
        side_effect=StorageObjectNotFound("tools/x/missing.jpg"),
    ):
        response = client.get("/media/tools/x/missing.jpg")

    assert response.status_code == 404


def test_get_media_accepts_keys_with_slashes(client):
    """storage_key contient des slashes (ex. tools/{id}/xxx.jpg) — vérifie
    que la route {storage_key:path} les capture bien en entier."""
    fake_object = {"Body": io.BytesIO(b"x"), "ContentType": "image/png"}
    with patch("app.api.media.get_object_stream") as mock_get:
        mock_get.return_value = fake_object
        client.get("/media/tools/abc-123/deep/nested/photo.png")

    mock_get.assert_called_once_with("tools/abc-123/deep/nested/photo.png")
