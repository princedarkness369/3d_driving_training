from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import resolve_trainee_id
from app.core.database import get_db
from app.core.security import get_current_user
from app.models.domain_models import AiReadinessReport, GpsTelemetryLog, User
from app.schemas.analytics_schema import GpsLogIn, GpsLogOut, ReadinessOut
from app.services import booking_service, readiness_engine

router = APIRouter(tags=["analytics"])


@router.get("/readiness/latest", response_model=ReadinessOut)
async def latest(
    trainee_id: int | None = None,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Latest stored report; computed on the fly for a trainee with none yet."""
    target = await resolve_trainee_id(db, user, trainee_id)
    report = await db.scalar(
        select(AiReadinessReport).where(AiReadinessReport.trainee_id == target)
        .order_by(AiReadinessReport.generated_at.desc(), AiReadinessReport.report_id.desc())
        .limit(1)
    )
    return report or await readiness_engine.compute(db, target)


@router.get("/readiness/history", response_model=list[ReadinessOut])
async def history(
    trainee_id: int | None = None,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    target = await resolve_trainee_id(db, user, trainee_id)
    reports = (await db.scalars(
        select(AiReadinessReport).where(AiReadinessReport.trainee_id == target)
        .order_by(AiReadinessReport.generated_at.desc(), AiReadinessReport.report_id.desc())
        .limit(20)
    )).all()
    return list(reversed(reports))


@router.post(
    "/sessions/{session_id}/gps-log",
    response_model=GpsLogOut,
    status_code=status.HTTP_201_CREATED,
)
async def gps_log(
    session_id: int,
    data: GpsLogIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    session = await booking_service.own_session(db, session_id, user)
    if session.status == "Cancelled":
        raise HTTPException(status.HTTP_409_CONFLICT, "This lesson was cancelled")
    log = GpsTelemetryLog(
        session_id=session_id,
        **data.model_dump(exclude={"route_geojson"}),
        route_geojson=data.route_geojson.model_dump(mode="json"),
    )
    db.add(log)
    await readiness_engine.save_report(db, session.trainee_id)
    await db.commit()
    await db.refresh(log)
    return log
