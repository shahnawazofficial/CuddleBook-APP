from typing import Annotated

from fastapi import APIRouter, Depends
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.db.session import get_db
from app.models.book import Book
from app.models.chapter import Chapter
from app.models.task import Task
from app.models.user import User
from app.schemas.common import MessageResponse
from app.schemas.profile import ProfileRead, ProfileStats, ProfileUpdate
from app.schemas.user import UserRead

router = APIRouter()


def profile_stats(db: Session, user_id: int) -> ProfileStats:
    books_created = db.scalar(select(func.count(Book.id)).where(Book.user_id == user_id, Book.deleted_at.is_(None))) or 0
    chapters_written = (
        db.scalar(select(func.count(Chapter.id)).join(Book).where(Book.user_id == user_id, Chapter.deleted_at.is_(None))) or 0
    )
    tasks_completed = db.scalar(select(func.count(Task.id)).where(Task.user_id == user_id, Task.status == "done")) or 0
    return ProfileStats(books_created=books_created, chapters_written=chapters_written, tasks_completed=tasks_completed)


@router.get("", response_model=ProfileRead)
def get_profile(current_user: Annotated[User, Depends(get_current_user)], db: Annotated[Session, Depends(get_db)]):
    return ProfileRead(user=UserRead.model_validate(current_user), stats=profile_stats(db, current_user.id))


@router.patch("", response_model=UserRead)
def update_profile(
    payload: ProfileUpdate,
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
):
    for field, value in payload.model_dump(exclude_unset=True).items():
        if isinstance(value, str):
            value = value.strip()
        setattr(current_user, field, value)
    db.add(current_user)
    db.commit()
    db.refresh(current_user)
    return current_user


@router.delete("", response_model=MessageResponse)
def delete_account(current_user: Annotated[User, Depends(get_current_user)], db: Annotated[Session, Depends(get_db)]):
    db.delete(current_user)
    db.commit()
    return MessageResponse(message="Account deleted")
