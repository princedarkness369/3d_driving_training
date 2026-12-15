from fastapi import APIRouter, Depends, HTTPException, Request, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.schemas import auth_schema as schemas
from app.core.database import get_db
from app.core.security import create_access_token, get_current_user, login_throttle, verify_password
from app.models.domain_models import User
from app.services.booking_service import register_user

router = APIRouter(prefix="/auth", tags=["auth"])


def _token_response(user: User) -> schemas.TokenOut:
    return schemas.TokenOut(
        access_token=create_access_token(user.user_id),
        user=schemas.UserOut.model_validate(user),
    )


@router.post("/register", response_model=schemas.TokenOut, status_code=status.HTTP_201_CREATED)
async def register(data: schemas.RegisterIn, request: Request, db: AsyncSession = Depends(get_db)):
    # Throttled so the instructor invite code cannot be guessed.
    key = f"register:{request.client.host if request.client else 'unknown'}"
    login_throttle.check(key)
    try:
        user = await register_user(db, data)
    except HTTPException as error:
        if error.status_code == status.HTTP_403_FORBIDDEN:
            login_throttle.record_failure(key)
        raise
    return _token_response(user)


@router.post("/login", response_model=schemas.TokenOut)
async def login(data: schemas.LoginIn, request: Request, db: AsyncSession = Depends(get_db)):
    email = data.email.lower()
    key = f"login:{request.client.host if request.client else 'unknown'}:{email}"
    login_throttle.check(key)
    user = await db.scalar(select(User).where(User.email == email))
    valid = verify_password(data.password, user.password_hash if user else None)
    if not valid or not user.is_active:
        login_throttle.record_failure(key)
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Incorrect email or password")
    login_throttle.reset(key)
    return _token_response(user)


@router.get("/me", response_model=schemas.UserOut)
async def me(user: User = Depends(get_current_user)):
    return user
