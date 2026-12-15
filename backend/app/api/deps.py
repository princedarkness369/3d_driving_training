"""Object-level authorisation shared by the routers."""
from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.security import ROLE_INSTRUCTOR, ROLE_TRAINEE
from app.models.domain_models import TrainingSession, User


async def resolve_trainee_id(db: AsyncSession, user: User, trainee_id: int | None) -> int:
    """Which trainee's data may this user read?

    A trainee reads only their own. An instructor reads a trainee who has a
    lesson with them that is not cancelled.
    """
    if user.role == ROLE_TRAINEE:
        if trainee_id not in (None, user.user_id):
            raise HTTPException(status.HTTP_403_FORBIDDEN, "You can only read your own data")
        return user.user_id
    if user.role != ROLE_INSTRUCTOR:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Trainee or instructor access required")
    if trainee_id is None:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "trainee_id is required")
    linked = await db.scalar(
        select(TrainingSession.session_id).where(
            TrainingSession.instructor_id == user.user_id,
            TrainingSession.trainee_id == trainee_id,
            TrainingSession.status != "Cancelled",
        ).limit(1)
    )
    if linked is None:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "This trainee is not assigned to you")
    return trainee_id
