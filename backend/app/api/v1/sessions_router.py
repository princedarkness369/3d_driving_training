from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import aliased

from app.core.clock import local_now
from app.core.database import get_db
from app.core.security import (
    ROLE_TRAINEE, get_current_user, require_instructor, require_trainee,
)
from app.models.domain_models import (
    Instructor, SimulatorSession, SkillEvaluation, TrainingSession, User,
)
from app.schemas.session_schema import (
    BookingIn, EvaluationIn, EvaluationOut, InstructorOut, SessionOut, StatusIn,
)
from app.services import booking_service, readiness_engine

router = APIRouter(tags=["sessions"])


async def _list_sessions(db: AsyncSession, *conditions) -> list[SessionOut]:
    trainee_user, instructor_user = aliased(User), aliased(User)
    runs = (
        select(
            SimulatorSession.training_session_id.label("session_id"),
            func.count().label("run_count"),
            func.max(SimulatorSession.score).label("best_score"),
        )
        .group_by(SimulatorSession.training_session_id)
        .subquery()
    )
    rows = (await db.execute(
        select(
            TrainingSession, trainee_user.full_name, instructor_user.full_name,
            runs.c.run_count, runs.c.best_score, SkillEvaluation.eval_id,
        )
        .join(trainee_user, trainee_user.user_id == TrainingSession.trainee_id)
        .join(instructor_user, instructor_user.user_id == TrainingSession.instructor_id)
        .outerjoin(runs, runs.c.session_id == TrainingSession.session_id)
        .outerjoin(SkillEvaluation, SkillEvaluation.session_id == TrainingSession.session_id)
        .where(*conditions)
        .order_by(TrainingSession.session_date, TrainingSession.start_time)
    )).all()
    return [
        SessionOut(
            session_id=s.session_id, session_date=s.session_date, start_time=s.start_time,
            end_time=s.end_time, status=s.status, trainee_id=s.trainee_id, trainee_name=trainee,
            instructor_id=s.instructor_id, instructor_name=instructor,
            sim_run_count=count or 0, best_sim_score=best, evaluated=eval_id is not None,
        )
        for s, trainee, instructor, count, best, eval_id in rows
    ]


async def _one(db: AsyncSession, session_id: int) -> SessionOut:
    return (await _list_sessions(db, TrainingSession.session_id == session_id))[0]


@router.get("/instructors", response_model=list[InstructorOut])
async def instructors(_: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    rows = (await db.scalars(
        select(Instructor).join(User, User.user_id == Instructor.instructor_id)
        .where(User.is_active.is_(True)).order_by(User.full_name)
    )).all()
    return [
        InstructorOut(
            instructor_id=i.instructor_id, full_name=i.user.full_name,
            experience_years=i.experience_years, vehicle_plate=i.vehicle_plate,
        )
        for i in rows
    ]


@router.get("/sessions/my", response_model=list[SessionOut])
async def my_sessions(user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    column = TrainingSession.trainee_id if user.role == ROLE_TRAINEE else TrainingSession.instructor_id
    return await _list_sessions(db, column == user.user_id)


@router.post("/sessions", response_model=SessionOut, status_code=status.HTTP_201_CREATED)
async def book(
    data: BookingIn, user: User = Depends(require_trainee), db: AsyncSession = Depends(get_db)
):
    session = await booking_service.book_session(db, user.user_id, data)
    return await _one(db, session.session_id)


@router.patch("/sessions/{session_id}/status", response_model=SessionOut)
async def update_status(
    session_id: int,
    data: StatusIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    session = await booking_service.own_session(db, session_id, user, lock=True)
    if session.status != "Scheduled":
        raise HTTPException(status.HTTP_409_CONFLICT, "Only scheduled lessons can change status")
    if data.status == "Completed":
        if user.role == ROLE_TRAINEE:
            raise HTTPException(status.HTTP_403_FORBIDDEN, "Only the instructor can complete a lesson")
        # FR-08: completion happens together with the evaluation.
        raise HTTPException(
            status.HTTP_409_CONFLICT, "Submit the skill evaluation to complete this lesson"
        )
    if user.role == ROLE_TRAINEE and session.starts_at <= local_now():
        raise HTTPException(status.HTTP_409_CONFLICT, "The lesson has already started")
    session.status = "Cancelled"
    await db.commit()
    return await _one(db, session_id)


@router.post(
    "/sessions/{session_id}/evaluate",
    response_model=EvaluationOut,
    status_code=status.HTTP_201_CREATED,
)
async def evaluate(
    session_id: int,
    data: EvaluationIn,
    user: User = Depends(require_instructor),
    db: AsyncSession = Depends(get_db),
):
    session = await booking_service.own_session(db, session_id, user, lock=True)
    if session.status != "Scheduled":
        raise HTTPException(status.HTTP_409_CONFLICT, "This lesson is already closed")
    if session.starts_at > local_now():
        raise HTTPException(status.HTTP_409_CONFLICT, "The lesson has not started yet")
    evaluation = SkillEvaluation(session_id=session_id, **data.model_dump())
    session.status = "Completed"
    try:
        db.add(evaluation)
        await readiness_engine.save_report(db, session.trainee_id)
        await db.commit()
    except IntegrityError:
        await db.rollback()
        raise HTTPException(status.HTTP_409_CONFLICT, "This lesson was already evaluated") from None
    await db.refresh(evaluation)
    return evaluation
