"""Engine et session SQLAlchemy.

Aucun modèle métier ici (Phase 1). Ce module fournit uniquement
la mécanique de connexion, réutilisée par l'app FastAPI et par Alembic.
"""

from sqlalchemy import create_engine
from sqlalchemy.orm import declarative_base, sessionmaker

from app.core.config import settings

engine = create_engine(settings.database_url)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

# Base déclarative partagée par les futurs modèles (Phase 1+)
Base = declarative_base()


def get_db():
    """Dépendance FastAPI standard pour injecter une session DB."""
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
