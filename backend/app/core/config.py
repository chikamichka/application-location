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


settings = Settings()
