"""Optional demonstration data. Inserts only, with ON CONFLICT DO NOTHING.

Usage (from backend/, after you have run schema.sql in pgAdmin 4):
    python seed_demo_data.py
A password is generated and printed. To choose it, set SEED_PASSWORD first.

Demo rows use negative IDs so they never collide with the table sequences.
"""
import asyncio
import os
import secrets
from datetime import time, timedelta

from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert

from app.core.clock import local_now
from app.core.database import SessionLocal, engine
from app.core.security import hash_password
from app.models.domain_models import (
    GpsTelemetryLog, Instructor, SimScenario, SimulatorSession, SkillEvaluation,
    Trainee, TrainingSession, User,
)
from app.services.readiness_engine import PENALTIES, save_report, score_run

INSTRUCTORS = [
    ("instructor.one@demo.example.com", "Demo Instructor One", "DEMO-INS-001"),
    ("instructor.two@demo.example.com", "Demo Instructor Two", "DEMO-INS-002"),
]
TRAINEES = [
    ("trainee.one@demo.example.com", "Demo Trainee One"),
    ("trainee.two@demo.example.com", "Demo Trainee Two"),
]


async def ensure_user(db, email: str, name: str, role: str, password_hash: str) -> int:
    await db.execute(insert(User).values(
        full_name=name, email=email, password_hash=password_hash, role=role, is_active=True,
    ).on_conflict_do_nothing())
    user = await db.scalar(select(User).where(User.email == email))
    if user is None or user.role != role:
        raise SystemExit(f"Cannot use existing account {email} for demo role {role}")
    return user.user_id


async def main() -> None:
    password = os.environ.get("SEED_PASSWORD") or f"Dt1-{secrets.token_urlsafe(9)}"
    password_hash = hash_password(password)
    today = local_now().date()

    async with SessionLocal() as db:
        scenario = await db.scalar(
            select(SimScenario).where(SimScenario.code == "aqaba_hammamat_ayla")
        )
        if scenario is None:
            raise SystemExit("Scenario catalog is empty: run the seed INSERT in schema.sql first.")

        instructor_ids = []
        for email, name, license_number in INSTRUCTORS:
            user_id = await ensure_user(db, email, name, "Instructor", password_hash)
            await db.execute(insert(Instructor).values(
                instructor_id=user_id, license_number=license_number, experience_years=6,
            ).on_conflict_do_nothing())
            instructor_ids.append(user_id)

        trainee_ids = []
        for email, name in TRAINEES:
            user_id = await ensure_user(db, email, name, "Trainee", password_hash)
            await db.execute(insert(Trainee).values(
                trainee_id=user_id, license_type="Private", current_readiness=0,
            ).on_conflict_do_nothing())
            trainee_ids.append(user_id)

        # id, trainee, instructor, day offset, start hour, status
        lessons = [
            (-1, 0, 0, -7, 9, "Completed"),
            (-2, 0, 0, -3, 9, "Completed"),
            (-3, 0, 0, 0, 0, "Scheduled"),   # today, already started, ready to evaluate
            (-4, 1, 1, 2, 11, "Scheduled"),
        ]
        for session_id, trainee, instructor, offset, hour, state in lessons:
            await db.execute(insert(TrainingSession).values(
                session_id=session_id, session_date=today + timedelta(days=offset),
                start_time=time(hour), end_time=time(hour + 1), status=state,
                trainee_id=trainee_ids[trainee], instructor_id=instructor_ids[instructor],
            ).on_conflict_do_nothing())

        for key, base in ((-1, 62), (-2, 74)):
            await db.execute(insert(SkillEvaluation).values(
                eval_id=key, session_id=key, parking_score=base, priority_score=base + 5,
                steering_control=base + 8, traffic_compliance=base + 2,
                instructor_notes="Demonstration evaluation.",
            ).on_conflict_do_nothing())
            await db.execute(insert(GpsTelemetryLog).values(
                log_id=key, session_id=key, max_recorded_speed=46, overspeed_alerts_count=1,
                sudden_brakes_count=1, route_geojson={"type": "LineString", "coordinates": []},
            ).on_conflict_do_nothing())

        runs = ((-1, ["YIELD_SPEED_EXCEEDED", "OVERSPEED", "MISSING_INDICATOR"]),
                (-2, ["YIELD_SPEED_EXCEEDED"]))
        for run_id, codes in runs:
            await db.execute(insert(SimulatorSession).values(
                sim_id=run_id, trainee_id=trainee_ids[0], scenario_id=scenario.scenario_id,
                collisions_count=0, rules_violated=len(codes), score=score_run(codes),
                duration_seconds=118,
                violations_detail=[
                    {"code": c, "at_second": 20 * (i + 1), "penalty": PENALTIES[c]}
                    for i, c in enumerate(codes)
                ],
                played_at=local_now().astimezone() + timedelta(days=run_id),
            ).on_conflict_do_nothing())

        await save_report(db, trainee_ids[0])
        await db.commit()

    await engine.dispose()
    print("Demo data ready. Accounts (newly created ones use this password):")
    for row in INSTRUCTORS + TRAINEES:
        print(f"  {row[0]}")
    print(f"Password: {password}")


if __name__ == "__main__":
    asyncio.run(main())
