from datetime import date, timedelta
from typing import Annotated

from fastapi import APIRouter, Depends, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.api.v1.routes.chapters import get_user_chapter
from app.db.session import get_db
from app.models.mood import Mood
from app.models.user import User
from app.schemas.mood import MoodRead, MoodStats, MoodUpsert

router = APIRouter()


@router.get("", response_model=list[MoodRead])
def list_moods(
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
    start: date | None = None,
    end: date | None = None,
):
    statement = select(Mood).where(Mood.user_id == current_user.id)
    if start:
        statement = statement.where(Mood.date >= start)
    if end:
        statement = statement.where(Mood.date <= end)
    return db.scalars(statement.order_by(Mood.date.desc())).all()


@router.put("/daily", response_model=MoodRead)
def upsert_mood(payload: MoodUpsert, current_user: Annotated[User, Depends(get_current_user)], db: Annotated[Session, Depends(get_db)]):
    if payload.chapter_id:
        get_user_chapter(db, current_user.id, payload.chapter_id)
    mood = db.scalar(
        select(Mood).where(
            Mood.user_id == current_user.id,
            Mood.date == payload.date,
            Mood.chapter_id == payload.chapter_id,
        )
    )
    if mood is None:
        mood = Mood(user_id=current_user.id, date=payload.date, chapter_id=payload.chapter_id, mood=payload.mood.value)
    else:
        mood.mood = payload.mood.value
    db.add(mood)
    db.commit()
    db.refresh(mood)
    return mood


@router.get("/stats", response_model=MoodStats)
def mood_stats(
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
    days: int = 30,
):
    start = date.today() - timedelta(days=days)
    moods = db.scalars(select(Mood).where(Mood.user_id == current_user.id, Mood.date >= start)).all()
    distribution: dict[str, int] = {}
    for mood in moods:
        distribution[mood.mood] = distribution.get(mood.mood, 0) + 1
    return MoodStats(total=len(moods), distribution=distribution)
