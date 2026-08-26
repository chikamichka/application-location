from fastapi import FastAPI

from app.api.auth import router as auth_router
from app.api.health import router as health_router
from app.api.kyc import router as kyc_router
from app.api.users import router as users_router
from app.api.webhooks import router as webhooks_router

app = FastAPI(title="OutilsPrêt API")

app.include_router(health_router)
app.include_router(auth_router)
app.include_router(users_router)
app.include_router(kyc_router)
app.include_router(webhooks_router)
