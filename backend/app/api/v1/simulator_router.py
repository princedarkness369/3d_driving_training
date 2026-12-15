from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import resolve_trainee_id
from app.core.database import get_db
from app.core.security import get_current_user, require_trainee
from app.models.domain_models import SimScenario, SimulatorSession, TrainingSession, User
from app.schemas.simulator_schema import ScenarioOut, SimRunIn, SimRunOut
from app.services import readiness_engine

router = APIRouter(prefix="/simulator", tags=["simulator"])


def _run_out(run: SimulatorSession, **extra) -> SimRunOut:
    return SimRunOut(
        sim_id=run.sim_id, scenario_code=run.scenario.code,
        training_session_id=run.training_session_id, score=run.score,
        duration_seconds=run.duration_seconds, collisions_count=run.collisions_count,
        rules_violated=run.rules_violated, violations_detail=run.violations_detail,
        played_at=run.played_at, **extra,
    )


@router.get("/scenarios", response_model=list[ScenarioOut])
async def scenarios(_: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    return (await db.scalars(select(SimScenario).order_by(SimScenario.scenario_id))).all()


@router.post("/runs", response_model=SimRunOut, status_code=status.HTTP_201_CREATED)
async def submit_run(
    data: SimRunIn, user: User = Depends(require_trainee), db: AsyncSession = Depends(get_db)
):
    scenario = await db.scalar(select(SimScenario).where(SimScenario.code == data.scenario_code))
    if scenario is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Scenario not found")
    if data.training_session_id is not None:
        lesson = await db.get(TrainingSession, data.training_session_id)
        if lesson is None or lesson.trainee_id != user.user_id:
            raise HTTPException(status.HTTP_404_NOT_FOUND, "Lesson not found")

    before = (await readiness_engine.compute(db, user.user_id))["predicted_pass_probability"]
    codes = [v.code for v in data.violations_detail]
    collisions = sum(code in readiness_engine.COLLISION_CODES for code in codes)
    run = SimulatorSession(
        trainee_id=user.user_id,
        training_session_id=data.training_session_id,
        scenario_id=scenario.scenario_id,
        duration_seconds=data.duration_seconds,
        score=readiness_engine.score_run(codes),
        collisions_count=collisions,
        rules_violated=len(codes) - collisions,
        violations_detail=[
            {**v.model_dump(exclude_none=True), "penalty": readiness_engine.PENALTIES[v.code]}
            for v in data.violations_detail
        ],
    )
    run.scenario = scenario
    db.add(run)
    after = (await readiness_engine.save_report(db, user.user_id))["predicted_pass_probability"]
    await db.commit()
    await db.refresh(run, attribute_names=["played_at"])
    return _run_out(run, readiness_before=before, readiness_after=after)


@router.get("/runs", response_model=list[SimRunOut])
async def runs(
    trainee_id: int | None = None,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Trainees see their own runs; instructors pass trainee_id."""
    target = await resolve_trainee_id(db, user, trainee_id)
    rows = (await db.scalars(
        select(SimulatorSession).where(SimulatorSession.trainee_id == target)
        .order_by(SimulatorSession.played_at.desc()).limit(50)
    )).all()
    return [_run_out(run) for run in rows]
