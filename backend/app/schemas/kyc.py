from pydantic import BaseModel


class KycStartResponse(BaseModel):
    verification_session_id: str
    client_secret: str
    url: str | None = None
