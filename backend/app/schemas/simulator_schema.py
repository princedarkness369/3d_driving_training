from datetime import datetime
from typing import Literal

from pydantic import Field

from app.schemas.auth_schema import Input, Output

ViolationCode = Literal[
    "OFF_ROAD", "NPC_COLLISION", "OVERSPEED", "YIELD_SPEED_EXCEEDED", "YIELD_CUTOFF",
    "ROUNDABOUT_DIRECTION", "WRONG_WAY", "MISSING_INDICATOR",
]


class ScenarioOut(Output):
    scenario_id: int
    code: str
    title_en: str
    title_ar: str
    description_en: str
    description_ar: str
    area_name: str
    difficulty: str
    speed_limit_kmh: int
    world_file: str


class ViolationIn(Input):
    code: ViolationCode
    at_second: float = Field(ge=0, le=7200)
    speed_kmh: float | None = Field(default=None, ge=0, le=300)
    zone: str | None = Field(default=None, max_length=40)
    penalty: int | None = Field(default=None, ge=0, le=100)


class SimRunIn(Input):
    """The RUN_COMPLETED bridge payload plus the optional linked lesson.

    score, collisions_count, rules_violated and penalties are accepted for
    contract compatibility but recalculated by the server.
    """

    scenario_code: str = Field(min_length=1, max_length=60)
    training_session_id: int | None = None
    score: int | None = Field(default=None, ge=0, le=100)
    duration_seconds: int = Field(ge=1, le=7200)
    collisions_count: int | None = Field(default=None, ge=0)
    rules_violated: int | None = Field(default=None, ge=0)
    violations_detail: list[ViolationIn] = Field(max_length=500)


class SimRunOut(Output):
    sim_id: int
    scenario_code: str
    training_session_id: int | None
    score: int
    duration_seconds: int
    collisions_count: int
    rules_violated: int
    violations_detail: list[dict]
    played_at: datetime
    readiness_before: float | None = None
    readiness_after: float | None = None
