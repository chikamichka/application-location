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

Nouvelles variables Phase 1 :
- `JWT_SECRET_KEY` — générer avec `python3 -c "import secrets; print(secrets.token_hex(32))"`
- `STRIPE_SECRET_KEY` — clé test Stripe (voir Phase 0)
- `STRIPE_IDENTITY_WEBHOOK_SECRET` — récupérée via `stripe listen --forward-to localhost:8000/webhooks/stripe-identity` (Stripe CLI) en local, ou depuis le dashboard Stripe (Developers → Webhooks) une fois un endpoint configuré

## Auth & profil (Phase 1)

- `POST /auth/register` — email + mot de passe (hashé en argon2)
- `POST /auth/login` — renvoie `access_token` (15 min) + `refresh_token` (30 jours)
- `POST /auth/refresh` — échange le refresh token contre un nouvel access token
- `GET /users/me` / `PATCH /users/me` — nécessite `Authorization: Bearer <access_token>`

Tout est testable directement via Swagger UI : http://localhost:8000/docs

## KYC — Stripe Identity (Phase 1, sandbox)

- `POST /kyc/start` (authentifié) — crée une session Stripe Identity, passe `identity_status` à `pending`
- `POST /webhooks/stripe-identity` — reçoit les événements Stripe (signature vérifiée), met à jour `identity_status`

**Tester le webhook en local** (nécessite le Stripe CLI, https://stripe.com/docs/stripe-cli) :
```bash
stripe listen --forward-to localhost:8000/webhooks/stripe-identity
# note le "whsec_..." affiché -> à mettre dans STRIPE_IDENTITY_WEBHOOK_SECRET

stripe trigger identity.verification_session.verified
```

## i18n

Langue déduite de l'en-tête `Accept-Language` (`fr` par défaut, `en` sinon).
Fichiers de traduction : `app/locales/fr.json` / `app/locales/en.json`.

## Stockage — MinIO (Phase 2, dev local)

Auto-hébergé via `docker-compose.yml` (service `storage` + `storage-init` qui
crée le bucket automatiquement au démarrage) — **zéro inscription externe,
zéro carte bancaire**. Console web d'administration : http://localhost:9001
(identifiants par défaut `minioadmin` / `minioadmin`, à changer avant toute
mise en production).

Le code (`app/core/storage.py`) utilise `boto3` (client S3 standard) —
basculer vers un vrai fournisseur cloud (Cloudflare R2, Backblaze B2, AWS S3)
plus tard ne demande que de changer les 4 variables `STORAGE_*` dans
`.env.local`, aucune ligne de code à toucher.

## Annonces, photos, disponibilité, recherche (Phase 2)

- `POST /tools` / `GET /tools/{id}` / `PATCH /tools/{id}` / `DELETE /tools/{id}` (soft-delete) / `GET /tools/mine`
- `POST /tools/{id}/photos` (multipart/form-data, champ `file`) / `DELETE /tools/{id}/photos/{photo_id}` — limite configurable via `MAX_PHOTOS_PER_TOOL` (8 par défaut)
- `POST /tools/{id}/availability` (bloquer/débloquer une plage de dates) / `GET /tools/{id}/availability?from=...&to=...`
- `GET /tools/search?keyword=&category=&from=&to=&lat=&lng=&radius_km=` — logique de disponibilité réutilisée depuis `app/services/availability.py` (même fonction qui servira aux réservations en Phase 4), distance calculée par formule haversine (`app/services/geo.py`, pas de PostGIS)

Tout testable via Swagger UI : http://localhost:8000/docs

## Lint & tests

```bash
ruff check .
pytest -v
```
