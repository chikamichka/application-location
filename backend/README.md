# OutilsPrêt — Backend (FastAPI)

Phase 0 : squelette technique uniquement. Aucune logique métier.

## Lancer en local (avec Docker — recommandé)

Depuis la racine du monorepo (pas depuis `backend/`) :

```bash
docker compose up --build
```

- API disponible sur http://localhost:8000
- Vérifier : `curl http://localhost:8000/health` → `{"status":"ok"}`

## Lancer en local (sans Docker)

```bash
cd backend
python3 -m venv venv
source venv/bin/activate
pip install -r requirements-dev.txt

# Nécessite un PostgreSQL local qui tourne, puis :
export DATABASE_URL="postgresql+psycopg2://postgres:postgres@localhost:5432/outilspret_dev"

alembic upgrade head
uvicorn app.main:app --reload
```

## Migrations (Alembic)

```bash
# Créer une nouvelle migration
alembic revision -m "description de la migration"

# Appliquer les migrations
alembic upgrade head
```

La config de connexion vient uniquement de `app/core/config.py` (via variable
d'environnement `DATABASE_URL`) — jamais dupliquée dans `alembic.ini`.

## Variables d'environnement

Copier `.env.example` vers `.env.local` et adapter au besoin. `.env.local`
n'est jamais commité (voir `.gitignore`).

## Lint & tests

```bash
ruff check .
pytest -v
```
