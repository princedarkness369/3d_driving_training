from datetime import date, time
from typing import Literal

from pydantic import Field, model_validator

from app.schemas.auth_schema import Input, Output


class InstructorOut(Output):
    instructor_id: int
    full_name: str
    experience_years: int | None
    vehicle_plate: str | None


class BookingIn(Input):
    instructor_id: int
    session_date: date
    start_time: time
    end_time: time

    @model_validator(mode="after")
    def _naive_times(self):
        if self.start_time.tzinfo or self.end_time.tzinfo:
            raise ValueError("Times must be local, without a time zone")
        return self


class SessionOut(Output):
    session_id: int
    session_date: date
    start_time: time
    end_time: time
    status: str
    trainee_id: int
    trainee_name: str
    instructor_id: int
    instructor_name: str
    sim_run_count: int
    best_sim_score: int | None
    evaluated: bool


class StatusIn(Input):
    status: Literal["Completed", "Cancelled"]


class EvaluationIn(Input):
    parking_score: int = Field(ge=0, le=100)
    priority_score: int = Field(ge=0, le=100)
    steering_control: int = Field(ge=0, le=100)
    traffic_compliance: int = Field(ge=0, le=100)
    instructor_notes: str | None = Field(default=None, max_length=2000)


class EvaluationOut(Output):
    eval_id: int
    session_id: int
    parking_score: int
    priority_score: int
    steering_control: int
    traffic_compliance: int
    instructor_notes: str | None
