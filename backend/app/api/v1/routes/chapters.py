from datetime import UTC, datetime
from typing import Annotated

from fastapi import APIRouter, Depends, status
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.api.v1.routes.books import get_user_book
from app.core.exceptions import AppError
from app.db.session import get_db
from app.models.book import Book
from app.models.chapter import Chapter
from app.models.user import User
from app.schemas.chapter import ChapterCreate, ChapterRead, ChapterReorderItem, ChapterUpdate
from app.schemas.common import MessageResponse

router = APIRouter()


def get_user_chapter(db: Session, user_id: int, chapter_id: int) -> Chapter:
    chapter = db.scalar(
        select(Chapter)
        .join(Book)
        .where(Chapter.id == chapter_id, Chapter.deleted_at.is_(None), Book.user_id == user_id, Book.deleted_at.is_(None))
    )
    if chapter is None:
        raise AppError("Chapter not found", status.HTTP_404_NOT_FOUND)
    return chapter


@router.get("/books/{book_id}/chapters", response_model=list[ChapterRead])
def list_chapters(
    book_id: int,
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
):
    get_user_book(db, current_user.id, book_id)
    return db.scalars(
        select(Chapter).where(Chapter.book_id == book_id, Chapter.deleted_at.is_(None)).order_by(Chapter.chapter_number)
    ).all()


@router.post("/books/{book_id}/chapters", response_model=ChapterRead, status_code=status.HTTP_201_CREATED)
def create_chapter(
    book_id: int,
    payload: ChapterCreate,
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
):
    book = get_user_book(db, current_user.id, book_id)
    next_number = (
        db.scalar(select(func.max(Chapter.chapter_number)).where(Chapter.book_id == book.id, Chapter.deleted_at.is_(None)))
        or 0
    ) + 1
    chapter = Chapter(book_id=book.id, chapter_number=next_number, title=payload.title.strip(), content=payload.content)
    book.updated_at = datetime.now(UTC)
    db.add(chapter)
    db.add(book)
    db.commit()
    db.refresh(chapter)
    return chapter


@router.get("/chapters/{chapter_id}", response_model=ChapterRead)
def get_chapter(chapter_id: int, current_user: Annotated[User, Depends(get_current_user)], db: Annotated[Session, Depends(get_db)]):
    return get_user_chapter(db, current_user.id, chapter_id)


@router.patch("/chapters/{chapter_id}", response_model=ChapterRead)
def update_chapter(
    chapter_id: int,
    payload: ChapterUpdate,
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
):
    chapter = get_user_chapter(db, current_user.id, chapter_id)
    for field, value in payload.model_dump(exclude_unset=True).items():
        if isinstance(value, str):
            value = value.strip()
        setattr(chapter, field, value)
    chapter.updated_at = datetime.now(UTC)
    chapter.book.updated_at = datetime.now(UTC)
    db.add(chapter)
    db.commit()
    db.refresh(chapter)
    return chapter


@router.post("/books/{book_id}/chapters/reorder", response_model=list[ChapterRead])
def reorder_chapters(
    book_id: int,
    payload: list[ChapterReorderItem],
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
):
    get_user_book(db, current_user.id, book_id)
    chapters = db.scalars(select(Chapter).where(Chapter.book_id == book_id, Chapter.deleted_at.is_(None))).all()
    chapter_by_id = {chapter.id: chapter for chapter in chapters}
    for item in payload:
        if item.id not in chapter_by_id:
            raise AppError("Invalid chapter in reorder request", status.HTTP_400_BAD_REQUEST)
        chapter_by_id[item.id].chapter_number = item.chapter_number
    db.commit()
    return db.scalars(select(Chapter).where(Chapter.book_id == book_id, Chapter.deleted_at.is_(None)).order_by(Chapter.chapter_number)).all()


@router.delete("/chapters/{chapter_id}", response_model=MessageResponse)
def delete_chapter(
    chapter_id: int,
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
):
    chapter = get_user_chapter(db, current_user.id, chapter_id)
    chapter.deleted_at = datetime.now(UTC)
    chapter.book.updated_at = datetime.now(UTC)
    db.add(chapter)
    db.commit()
    return MessageResponse(message="Chapter deleted")
