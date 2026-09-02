"""Client de stockage objet compatible S3.

Utilise `boto3` (client S3 standard) pointé vers l'endpoint configuré dans
les settings — MinIO auto-hébergé en dev local (voir docker-compose.yml,
zéro inscription externe nécessaire), swappable vers Cloudflare R2 /
Backblaze B2 / AWS S3 en ne changeant que la config, jamais ce module.

Décision : les URLs de lecture sont des URLs **présignées à durée limitée**
(`generate_presigned_url`) plutôt que des URLs publiques en dur. Ça marche
de la même façon que le bucket soit public ou privé, quel que soit le
fournisseur — pas besoin de configurer une politique de bucket public
différente pour chaque prestataire.
"""

import uuid

import boto3
from botocore.client import Config as BotoConfig
from botocore.exceptions import ClientError

from app.core.config import settings

_PRESIGNED_URL_EXPIRY_SECONDS = 3600


def _get_client(endpoint_url: str) -> "boto3.client":
    return boto3.client(
        "s3",
        endpoint_url=endpoint_url,
        aws_access_key_id=settings.storage_access_key,
        aws_secret_access_key=settings.storage_secret_key,
        region_name=settings.storage_region,
        config=BotoConfig(signature_version="s3v4"),
    )


class StorageError(Exception):
    """Levée pour toute erreur de communication avec le bucket."""


def build_storage_key(tool_id: uuid.UUID, filename: str) -> str:
    extension = filename.rsplit(".", 1)[-1].lower() if "." in filename else "bin"
    return f"tools/{tool_id}/{uuid.uuid4().hex}.{extension}"


def upload_file(storage_key: str, file_bytes: bytes, content_type: str | None) -> None:
    try:
        _get_client(settings.storage_endpoint_url).put_object(
            Bucket=settings.storage_bucket_name,
            Key=storage_key,
            Body=file_bytes,
            ContentType=content_type or "application/octet-stream",
        )
    except ClientError as exc:
        raise StorageError(f"Échec de l'upload vers le bucket : {exc}") from exc


def delete_file(storage_key: str) -> None:
    try:
        _get_client(settings.storage_endpoint_url).delete_object(
            Bucket=settings.storage_bucket_name, Key=storage_key
        )
    except ClientError as exc:
        raise StorageError(f"Échec de la suppression dans le bucket : {exc}") from exc


def get_presigned_url(storage_key: str) -> str:
    """Généré avec l'endpoint PUBLIC (storage_public_endpoint_url), pas
    l'endpoint interne — cette URL est destinée à être ouverte par un
    navigateur ou l'app mobile, en dehors du réseau Docker. Utiliser
    l'endpoint interne ici produirait une URL avec un hôte ("storage")
    injoignable depuis l'extérieur du réseau Docker."""
    try:
        return _get_client(settings.storage_public_endpoint_url).generate_presigned_url(
            "get_object",
            Params={"Bucket": settings.storage_bucket_name, "Key": storage_key},
            ExpiresIn=_PRESIGNED_URL_EXPIRY_SECONDS,
        )
    except ClientError as exc:
        raise StorageError(f"Échec de génération de l'URL : {exc}") from exc
