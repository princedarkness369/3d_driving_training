"""FastAPI entry point. Run from backend/: uvicorn app.main:app --reload"""
import logging

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError

from app.api.v1 import analytics_router, auth_router, sessions_router, simulator_router
from app.core.config import get_settings
from app.core.database import SessionLocal

logger = logging.getLogger("driving_track")

app = FastAPI(title="Driving Track 3D API", version="1.0.0")
app.add_middleware(
    CORSMiddleware,
    allow_origins=get_settings().cors_origin_list,
    allow_origin_regex=r"^https?://(localhost|127\.0\.0\.1)(:\d+)?$",
    allow_methods=["GET", "POST", "PATCH"],
    allow_headers=["Authorization", "Content-Type"],
)


@app.middleware("http")
async def security_headers(request: Request, call_next):
    response = await call_next(request)
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["X-Frame-Options"] = "DENY"
    response.headers["Referrer-Policy"] = "no-referrer"
    if request.url.path.startswith("/api/"):
        response.headers["Cache-Control"] = "no-store"
    return response


@app.exception_handler(SQLAlchemyError)
async def database_error(_: Request, error: SQLAlchemyError):
    # Details go to the server log only.
    logger.error("Database error", exc_info=error)
    return JSONResponse(status_code=500, content={"detail": "Database error"})


for module in (auth_router, sessions_router, simulator_router, analytics_router):
    app.include_router(module.router, prefix="/api/v1")


@app.get("/health", tags=["health"])
async def health():
    try:
        async with SessionLocal() as db:
            await db.execute(text("SELECT 1"))
    except (SQLAlchemyError, OSError):
        return JSONResponse(status_code=503, content={"status": "degraded", "database": "unreachable"})
    return {"status": "ok", "database": "connected"}
