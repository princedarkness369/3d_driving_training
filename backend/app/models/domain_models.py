"""ORM mapping of the nine tables in schema.sql (specification section 3.3).

The application never creates or alters tables.
"""
from datetime import date, datetime, time
from typing import Any

from sqlalchemy import Boolean, Date, DateTime, ForeignKey, Integer, Numeric, String, Text, Time, func
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Base

Percent = Numeric(5, 2, asdecimal=False)
Timestamp = DateTime(timezone=True)


class User(Base):
    __tablename__ = "users"

    user_id: Mapped[int] = mapped_column(Integer, primary_key=True)
    full_name: Mapped[str] = mapped_column(String(120))
    email: Mapped[str] = mapped_column(String(150), unique=True)
    password_hash: Mapped[str] = mapped_column(Text)
    phone: Mapped[str | None] = mapped_column(String(25))
    role: Mapped[str] = mapped_column(String(20))
    is_active: Mapped[bool] = mapped_column(Boolean, server_default="true")
    created_at: Mapped[datetime] = mapped_column(Timestamp, server_default=func.now())


class Trainee(Base):
    __tablename__ = "trainees"

    trainee_id: Mapped[int] = mapped_column(ForeignKey("users.user_id"), primary_key=True)
    national_id: Mapped[str | None] = mapped_column(String(20), unique=True)
    license_type: Mapped[str] = mapped_column(String(40))
    current_readiness: Mapped[float] = mapped_column(Percent, server_default="0")


class Instructor(Base):
    __tablename__ = "instructors"

    instructor_id: Mapped[int] = mapped_column(ForeignKey("users.user_id"), primary_key=True)
    license_number: Mapped[str] = mapped_column(String(40), unique=True)
    experience_years: Mapped[int | None] = mapped_column(Integer)
    vehicle_plate: Mapped[str | None] = mapped_column(String(25))

    user: Mapped[User] = relationship(lazy="joined")


class TrainingSession(Base):
    __tablename__ = "training_sessions"

    session_id: Mapped[int] = mapped_column(Integer, primary_key=True)
    session_date: Mapped[date] = mapped_column(Date)
    start_time: Mapped[time] = mapped_column(Time)
    end_time: Mapped[time] = mapped_column(Time)
    status: Mapped[str] = mapped_column(String(20), server_default="Scheduled")
    trainee_id: Mapped[int] = mapped_column(ForeignKey("trainees.trainee_id"))
    instructor_id: Mapped[int] = mapped_column(ForeignKey("instructors.instructor_id"))
    created_at: Mapped[datetime] = mapped_column(Timestamp, server_default=func.now())

    @property
    def starts_at(self) -> datetime:
        return datetime.combine(self.session_date, self.start_time)


class SimScenario(Base):
    __tablename__ = "sim_scenarios"

    scenario_id: Mapped[int] = mapped_column(Integer, primary_key=True)
    code: Mapped[str] = mapped_column(String(60), unique=True)
    title_en: Mapped[str] = mapped_column(String(150))
    title_ar: Mapped[str] = mapped_column(String(150))
    description_en: Mapped[str] = mapped_column(Text)
    description_ar: Mapped[str] = mapped_column(Text)
    area_name: Mapped[str] = mapped_column(String(100))
    difficulty: Mapped[str] = mapped_column(String(20))
    speed_limit_kmh: Mapped[int] = mapped_column(Integer, server_default="40")
    world_file: Mapped[str] = mapped_column(String(120), server_default="aqaba_ayla_world.json")


class SimulatorSession(Base):
    __tablename__ = "simulator_sessions"

    sim_id: Mapped[int] = mapped_column(Integer, primary_key=True)
    trainee_id: Mapped[int] = mapped_column(ForeignKey("trainees.trainee_id"))
    training_session_id: Mapped[int | None] = mapped_column(
        ForeignKey("training_sessions.session_id")
    )
    scenario_id: Mapped[int] = mapped_column(ForeignKey("sim_scenarios.scenario_id"))
    collisions_count: Mapped[int] = mapped_column(Integer)
    rules_violated: Mapped[int] = mapped_column(Integer)
    score: Mapped[int] = mapped_column(Integer)
    duration_seconds: Mapped[int] = mapped_column(Integer)
    violations_detail: Mapped[list[dict[str, Any]]] = mapped_column(JSONB)
    played_at: Mapped[datetime] = mapped_column(Timestamp, server_default=func.now())

    scenario: Mapped[SimScenario] = relationship(lazy="joined")


class SkillEvaluation(Base):
    __tablename__ = "skill_evaluations"

    eval_id: Mapped[int] = mapped_column(Integer, primary_key=True)
    session_id: Mapped[int] = mapped_column(
        ForeignKey("training_sessions.session_id"), unique=True
    )
    parking_score: Mapped[int] = mapped_column(Integer)
    priority_score: Mapped[int] = mapped_column(Integer)
    steering_control: Mapped[int] = mapped_column(Integer)
    traffic_compliance: Mapped[int] = mapped_column(Integer)
    instructor_notes: Mapped[str | None] = mapped_column(Text)
    evaluated_at: Mapped[datetime] = mapped_column(Timestamp, server_default=func.now())


class GpsTelemetryLog(Base):
    __tablename__ = "gps_telemetry_logs"

    log_id: Mapped[int] = mapped_column(Integer, primary_key=True)
    session_id: Mapped[int] = mapped_column(ForeignKey("training_sessions.session_id"))
    max_recorded_speed: Mapped[float] = mapped_column(Percent)
    overspeed_alerts_count: Mapped[int] = mapped_column(Integer)
    sudden_brakes_count: Mapped[int] = mapped_column(Integer)
    route_geojson: Mapped[dict[str, Any]] = mapped_column(JSONB)
    recorded_at: Mapped[datetime] = mapped_column(Timestamp, server_default=func.now())


class AiReadinessReport(Base):
    __tablename__ = "ai_readiness_reports"

    report_id: Mapped[int] = mapped_column(Integer, primary_key=True)
    trainee_id: Mapped[int] = mapped_column(ForeignKey("trainees.trainee_id"))
    predicted_pass_probability: Mapped[float] = mapped_column(Percent)
    sim_component: Mapped[float] = mapped_column(Percent)
    eval_component: Mapped[float] = mapped_column(Percent)
    gps_component: Mapped[float] = mapped_column(Percent)
    progress_component: Mapped[float] = mapped_column(Percent)
    weakness_recommendation: Mapped[str] = mapped_column(Text)
    recommended_scenario_code: Mapped[str | None] = mapped_column(
        String(60), ForeignKey("sim_scenarios.code")
    )
    generated_at: Mapped[datetime] = mapped_column(Timestamp, server_default=func.now())
