"""Atomic registration, interval-overlap booking and session lifecycle."""
import hmac
from datetime import datetime

from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.clock import local_now
from app.core.config import get_settings
from app.core.security import ROLE_INSTRUCTOR, hash_password
from app.models.domain_models import Instructor, Trainee, TrainingSession, User
from app.schemas.auth_schema import RegisterIn
from app.schemas.session_schema import BookingIn


async def register_user(db: AsyncSession, data: RegisterIn) -> User:
    """The users row and the role row commit together or not at all."""
    if data.role == ROLE_INSTRUCTOR:
        expected = get_settings().INSTRUCTOR_INVITE_CODE
        if not expected or not hmac.compare_digest((data.invite_code or "").encode(), expected.encode()):
            raise HTTPException(status.HTTP_403_FORBIDDEN, "Invalid instructor invite code")

    email = data.email.lower()
    if await db.scalar(select(User.user_id).where(User.email == email)) is not None:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "Email address is already registered.")

    user = User(
        full_name=data.full_name, email=email, password_hash=hash_password(data.password),
        phone=data.phone, role=data.role, is_active=True,
    )
    try:
        db.add(user)
        await db.flush()
        if data.role == ROLE_INSTRUCTOR:
            db.add(Instructor(
                instructor_id=user.user_id, license_number=data.license_number,
                experience_years=data.experience_years, vehicle_plate=data.vehicle_plate,
            ))
        else:
            db.add(Trainee(
                trainee_id=user.user_id, national_id=data.national_id,
                license_type=data.license_type, current_readiness=0,
            ))
        await db.commit()
    except IntegrityError:
        await db.rollback()
        raise HTTPException(
            status.HTTP_400_BAD_REQUEST, "Email, national ID or license number is already registered."
        ) from None
    await db.refresh(user)
    return user


def intervals_overlap(s1, e1, s2, e2) -> bool:
    """[s1, e1) overlaps [s2, e2) iff s1 < e2 and e1 > s2."""
    return s1 < e2 and e1 > s2


async def book_session(db: AsyncSession, trainee_id: int, data: BookingIn) -> TrainingSession:
    if data.end_time <= data.start_time:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "End time must be strictly after start time.")
    if datetime.combine(data.session_date, data.start_time) <= local_now():
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "The lesson must start in the future.")

    # Row locks serialise concurrent bookings, so two requests cannot both
    # pass the overlap check.
    trainee = await db.scalar(
        select(Trainee.trainee_id).where(Trainee.trainee_id == trainee_id).with_for_update()
    )
    instructor = await db.scalar(
        select(Instructor.instructor_id)
        .where(Instructor.instructor_id == data.instructor_id).with_for_update()
    )
    if trainee is None or instructor is None:
        await db.rollback()
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Trainee or instructor not found")

    overlap = (
        TrainingSession.session_date == data.session_date,
        TrainingSession.status != "Cancelled",
        TrainingSession.start_time < data.end_time,
        TrainingSession.end_time > data.start_time,
    )
    for column, value, message in (
        (TrainingSession.instructor_id, data.instructor_id,
         "Instructor already has an overlapping session during this time window."),
        (TrainingSession.trainee_id, trainee_id, "You already have a lesson during this time window."),
    ):
        if await db.scalar(select(TrainingSession.session_id).where(column == value, *overlap).limit(1)) is not None:
            await db.rollback()
            raise HTTPException(status.HTTP_409_CONFLICT, message)

    session = TrainingSession(**data.model_dump(), trainee_id=trainee_id, status="Scheduled")
    db.add(session)
    await db.commit()
    await db.refresh(session)
    return session


async def own_session(
    db: AsyncSession, session_id: int, user: User, lock: bool = False
) -> TrainingSession:
    """Return the lesson only to its two participants; anyone else gets 404."""
    query = select(TrainingSession).where(TrainingSession.session_id == session_id)
    if lock:
        query = query.with_for_update()
    session = await db.scalar(query)
    if session is None or user.user_id not in (session.trainee_id, session.instructor_id):
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Session not found")
    return session
