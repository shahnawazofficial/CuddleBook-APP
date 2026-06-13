from typing import Annotated

from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.db.session import get_db
from app.models.book import Book
from app.models.chapter import Chapter
from app.models.mood import Mood
from app.models.user import User
from app.schemas.search import SearchResult
from app.services.content_service import quill_plain_text, snippet_for

router = APIRouter()


@router.get("", response_model=list[SearchResult])
def search(
    q: str,
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
    book_id: int | None = None,
    mood: str | None = None,
):
    statement = select(Chapter).join(Book).where(Book.user_id == current_user.id, Book.deleted_at.is_(None), Chapter.deleted_at.is_(None))
    if book_id:
        statement = statement.where(Book.id == book_id)
    chapters = db.scalars(statement.order_by(Chapter.updated_at.desc())).all()
    results: list[SearchResult] = []
    for chapter in chapters:
        text = quill_plain_text(chapter.content)
        haystack = f"{chapter.title}\n{text}".lower()
        if q.lower() not in haystack:
            continue
        if mood:
            exists = db.scalar(select(Mood.id).where(Mood.chapter_id == chapter.id, Mood.mood == mood))
            if exists is None:
                continue
        results.append(
            SearchResult(
                book_id=chapter.book_id,
                book_title=chapter.book.title,
                chapter_id=chapter.id,
                chapter_title=chapter.title,
                snippet=snippet_for(text or chapter.title, q),
            )
        )
    return results
