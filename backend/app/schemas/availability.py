from datetime import date

from pydantic import BaseModel, model_validator


class AvailabilityUpdateRequest(BaseModel):
    start_date: date
    end_date: date
    is_blocked: bool

    @model_validator(mode="after")
    def check_date_order(self) -> "AvailabilityUpdateRequest":
        if self.end_date < self.start_date:
            raise ValueError("end_date doit être postérieure ou égale à start_date")
        return self


class AvailabilityDay(BaseModel):
    date: date
    is_blocked: bool


class AvailabilityResponse(BaseModel):
    days: list[AvailabilityDay]
