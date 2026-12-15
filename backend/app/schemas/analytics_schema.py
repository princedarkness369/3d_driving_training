from datetime import datetime
from typing import Literal

from pydantic import Field

from app.schemas.auth_schema import Input, Output


class RouteIn(Input):
    """GeoJSON LineString, coordinates as [longitude, latitude]."""

    type: Literal["LineString"] = "LineString"
    coordinates: list[tuple[float, float]] = Field(max_length=5000)


class GpsLogIn(Input):
    max_recorded_speed: float = Field(ge=0, le=300)
    overspeed_alerts_count: int = Field(ge=0, le=10000)
    sudden_brakes_count: int = Field(ge=0, le=10000)
    route_geojson: RouteIn


class GpsLogOut(Output):
    log_id: int
    session_id: int
    max_recorded_speed: float
    overspeed_alerts_count: int
    sudden_brakes_count: int
    recorded_at: datetime


class ReadinessOut(Output):
    predicted_pass_probability: float
    sim_component: float
    eval_component: float
    gps_component: float
    progress_component: float
    weakness_recommendation: str
    recommended_scenario_code: str | None
    generated_at: datetime
