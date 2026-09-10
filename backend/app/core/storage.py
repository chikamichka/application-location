"""Client de stockage objet compatible S3.

Utilise `boto3` (client S3 standard) pointé vers l'endpoint interne
(`storage_endpoint_url`) — MinIO auto-hébergé en dev local (voir
docker-compose.yml, zéro inscription externe nécessaire), swappable vers
Cloudflare R2 / Backblaze B2 / AWS S3 en ne changeant que la config, jamais
ce module.

Décision Phase 3 (remplace les URLs présignées de la Phase 2, voir
STATUT_Phase_2.md section 4bis) : le contenu est **streamé via l'API elle-
même** (`GET /media/{storage_key}`, voir app/api/media.py) plutôt que via
une URL signée pointant directement vers MinIO. Les URLs présignées avaient
un défaut structurel : le host qui y figure doit être joignable par le
client final, qui peut être un navigateur, l'émulateur Android (`10.0.2.2`),
un appareil physique, ou plus tard un vrai domaine de prod — autant de hosts
différents. En passant systématiquement par l'API (déjà résolue par le
client depuis la Phase 0), cette classe de bug disparaît pour de bon : un
seul host à connaître, quel que soit le client.
"""

import uuid

import boto3
from botocore.client import Config as BotoConfig
from botocore.exceptions import ClientError

from app.core.config import settings


def _get_client() -> "boto3.client":
    return boto3.client(
        "s3",
        endpoint_url=settings.storage_endpoint_url,
        aws_access_key_id=settings.storage_access_key,
        aws_secret_access_key=settings.storage_secret_key,
        region_name=settings.storage_region,
        config=BotoConfig(signature_version="s3v4"),
    )


class StorageError(Exception):
    """Levée pour toute erreur de communication avec le bucket."""


class StorageObjectNotFound(StorageError):
    """Levée spécifiquement quand la clé demandée n'existe pas dans le bucket."""


def build_storage_key(tool_id: uuid.UUID, filename: str) -> str:
    extension = filename.rsplit(".", 1)[-1].lower() if "." in filename else "bin"
    return f"tools/{tool_id}/{uuid.uuid4().hex}.{extension}"


def build_media_url(storage_key: str) -> str:
    """Chemin RELATIF vers le proxy /media — le client (Flutter, navigateur)
    préfixe avec son propre host API déjà connu (ex. `10.0.2.2:8000` en
    émulateur), jamais un host de stockage direct."""
    return f"/media/{storage_key}"


def upload_file(storage_key: str, file_bytes: bytes, content_type: str | None) -> None:
    try:
        _get_client().put_object(
            Bucket=settings.storage_bucket_name,
            Key=storage_key,
            Body=file_bytes,
            ContentType=content_type or "application/octet-stream",
        )
    except ClientError as exc:
        raise StorageError(f"Échec de l'upload vers le bucket : {exc}") from exc


def delete_file(storage_key: str) -> None:
    try:
        _get_client().delete_object(Bucket=settings.storage_bucket_name, Key=storage_key)
    except ClientError as exc:
        raise StorageError(f"Échec de la suppression dans le bucket : {exc}") from exc


def get_object_stream(storage_key: str):
    """Renvoie l'objet boto3 brut (dict avec 'Body' streamable et
    'ContentType') pour le endpoint proxy /media. Distingue "objet absent"
    (404 pour l'utilisateur) des autres erreurs (502, souci du bucket)."""
    try:
        return _get_client().get_object(Bucket=settings.storage_bucket_name, Key=storage_key)
    except ClientError as exc:
        error_code = exc.response.get("Error", {}).get("Code", "")
        if error_code in ("NoSuchKey", "404"):
            raise StorageObjectNotFound(storage_key) from exc
        raise StorageError(f"Échec de lecture du bucket : {exc}") from exc
