"""Configuration centralisée de l'application.

Toute la configuration passe par des variables d'environnement.
Ce module est la SOURCE UNIQUE de vérité pour la config — il est
réutilisé tel quel par Alembic (voir alembic/env.py) pour éviter
toute duplication de la chaîne de connexion à la base de données.
"""

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env.local",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    # Environnement d'exécution : local | staging | production
    environment: str = "local"

    # Base de données
    database_url: str = "postgresql+psycopg2://postgres:postgres@localhost:5432/outilspret_dev"

    # Auth JWT
    jwt_secret_key: str = "change-me-in-env-local"
    jwt_algorithm: str = "HS256"
    access_token_expire_minutes: int = 15
    refresh_token_expire_days: int = 30

    # Stripe (mode test — voir Phase 0 pour la création du compte)
    stripe_secret_key: str = ""
    stripe_identity_webhook_secret: str = ""

    # i18n — français par défaut (exigence légale québécoise, voir brief Phase 0)
    default_locale: str = "fr"


settings = Settings()
