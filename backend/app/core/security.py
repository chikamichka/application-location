"""Hashing de mot de passe (argon2) et gestion des tokens JWT.

Choix de bibliothèque (décision Phase 1, non triviale — brief demandait de
choisir et d'expliquer brièvement) :
- **argon2-cffi** plutôt que bcrypt : argon2id est l'algorithme recommandé
  par l'OWASP depuis plusieurs années (gagnant du Password Hashing
  Competition), résistant aux attaques GPU. bcrypt reste correct mais
  argon2 est le choix par défaut recommandé aujourd'hui pour un nouveau
  projet.
- **PyJWT** plutôt que python-jose : plus simple, activement maintenu,
  suffisant pour un usage HS256 classique (pas besoin de JWK/RSA ici).
"""

import uuid
from datetime import UTC, datetime, timedelta
from enum import Enum

import jwt
from argon2 import PasswordHasher
from argon2.exceptions import VerifyMismatchError

from app.core.config import settings

_password_hasher = PasswordHasher()


class TokenType(str, Enum):
    ACCESS = "access"
    REFRESH = "refresh"


def hash_password(plain_password: str) -> str:
    return _password_hasher.hash(plain_password)


def verify_password(plain_password: str, hashed_password: str) -> bool:
    try:
        return _password_hasher.verify(hashed_password, plain_password)
    except VerifyMismatchError:
        return False


def _create_token(user_id: uuid.UUID, token_type: TokenType, expires_delta: timedelta) -> str:
    now = datetime.now(UTC)
    payload = {
        "sub": str(user_id),
        "type": token_type.value,
        "iat": now,
        "exp": now + expires_delta,
    }
    return jwt.encode(payload, settings.jwt_secret_key, algorithm=settings.jwt_algorithm)


def create_access_token(user_id: uuid.UUID) -> str:
    return _create_token(
        user_id, TokenType.ACCESS, timedelta(minutes=settings.access_token_expire_minutes)
    )


def create_refresh_token(user_id: uuid.UUID) -> str:
    return _create_token(
        user_id, TokenType.REFRESH, timedelta(days=settings.refresh_token_expire_days)
    )


class InvalidTokenError(Exception):
    """Levée pour tout JWT invalide, expiré, ou du mauvais type."""


def decode_token(token: str, expected_type: TokenType) -> uuid.UUID:
    """Décode et valide un JWT, renvoie le user_id encodé dans `sub`.

    Lève InvalidTokenError pour toute anomalie (signature, expiration,
    type de token incorrect — ex. utiliser un refresh token comme access
    token) plutôt que de laisser fuiter l'exception PyJWT brute.
    """
    try:
        payload = jwt.decode(
            token, settings.jwt_secret_key, algorithms=[settings.jwt_algorithm]
        )
    except jwt.PyJWTError as exc:
        raise InvalidTokenError("Token invalide ou expiré") from exc

    if payload.get("type") != expected_type.value:
        raise InvalidTokenError("Type de token incorrect")

    try:
        return uuid.UUID(payload["sub"])
    except (KeyError, ValueError) as exc:
        raise InvalidTokenError("Token mal formé") from exc
