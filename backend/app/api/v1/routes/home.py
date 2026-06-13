from datetime import date
from typing import Annotated

from fastapi import APIRouter, Depends
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.db.session import get_db
from app.models.book import Book
from app.models.chapter import Chapter
from app.models.image import Image
from app.models.mood import Mood
from app.models.task import Task
from app.models.user import User

router = APIRouter()


@router.get("/summary")
def home_summary(current_user: Annotated[User, Depends(get_current_user)], db: Annotated[Session, Depends(get_db)]):
    total_books = db.scalar(select(func.count(Book.id)).where(Book.user_id == current_user.id, Book.deleted_at.is_(None))) or 0
    total_chapters = (
        db.scalar(select(func.count(Chapter.id)).join(Book).where(Book.user_id == current_user.id, Chapter.deleted_at.is_(None))) or 0
    )
    total_memories = db.scalar(select(func.count(Image.id)).where(Image.user_id == current_user.id)) or 0
    pending_tasks = db.scalar(select(func.count(Task.id)).where(Task.user_id == current_user.id, Task.status == "pending")) or 0
    today_mood = db.scalar(select(Mood.mood).where(Mood.user_id == current_user.id, Mood.date == date.today(), Mood.chapter_id.is_(None)))
    recent_chapters = db.scalars(
        select(Chapter)
        .join(Book)
        .where(Book.user_id == current_user.id, Book.deleted_at.is_(None), Chapter.deleted_at.is_(None))
        .order_by(Chapter.updated_at.desc())
        .limit(5)
    ).all()
    return {
        "greeting_name": current_user.name,
        "stats": {
            "total_books": total_books,
            "total_chapters": total_chapters,
            "total_memories": total_memories,
            "pending_tasks": pending_tasks,
            "today_mood": today_mood,
        },
        "continue_writing": [
            {
                "book_id": chapter.book_id,
                "book_title": chapter.book.title,
                "chapter_id": chapter.id,
                "chapter_title": chapter.title,
                "last_edited": chapter.updated_at,
            }
            for chapter in recent_chapters
        ],
    }
