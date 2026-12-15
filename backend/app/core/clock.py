"""Lesson dates and times are stored as local wall-clock values."""
from datetime import datetime
from zoneinfo import ZoneInfo

from app.core.config import get_settings


def local_now() -> datetime:
    return datetime.now(ZoneInfo(get_settings().APP_TIMEZONE)).replace(tzinfo=None)
