from datetime import UTC, datetime
from typing import Annotated

from fastapi import APIRouter, Depends, status
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.core.exceptions import AppError
from app.db.session import get_db
from app.models.book import Book
from app.models.chapter import Chapter
from app.models.user import User
from app.schemas.book import BookCreate, BookRead, BookUpdate
from app.schemas.common import MessageResponse

router = APIRouter()


def serialize_book(db: Session, book: Book) -> BookRead:
    chapter_count = db.scalar(
        select(func.count(Chapter.id)).where(Chapter.book_id == book.id, Chapter.deleted_at.is_(None))
    )
    return BookRead.model_validate(book).model_copy(update={"chapter_count": chapter_count or 0})


def get_user_book(db: Session, user_id: int, book_id: int) -> Book:
    book = db.scalar(select(Book).where(Book.id == book_id, Book.user_id == user_id, Book.deleted_at.is_(None)))
    if book is None:
        raise AppError("Book not found", status.HTTP_404_NOT_FOUND)
    return book


@router.get("", response_model=list[BookRead])
def list_books(current_user: Annotated[User, Depends(get_current_user)], db: Annotated[Session, Depends(get_db)]):
    books = db.scalars(
        select(Book).where(Book.user_id == current_user.id, Book.deleted_at.is_(None)).order_by(Book.updated_at.desc())
    ).all()
    return [serialize_book(db, book) for book in books]


@router.post("", response_model=BookRead, status_code=status.HTTP_201_CREATED)
def create_book(
    payload: BookCreate,
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
):
    book = Book(user_id=current_user.id, title=payload.title.strip(), description=payload.description, cover_url=payload.cover_url)
    db.add(book)
    db.commit()
    db.refresh(book)
    return serialize_book(db, book)


@router.get("/{book_id}", response_model=BookRead)
def get_book(book_id: int, current_user: Annotated[User, Depends(get_current_user)], db: Annotated[Session, Depends(get_db)]):
    return serialize_book(db, get_user_book(db, current_user.id, book_id))


@router.patch("/{book_id}", response_model=BookRead)
def update_book(
    book_id: int,
    payload: BookUpdate,
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
):
    book = get_user_book(db, current_user.id, book_id)
    for field, value in payload.model_dump(exclude_unset=True).items():
        if isinstance(value, str):
            value = value.strip()
        setattr(book, field, value)
    book.updated_at = datetime.now(UTC)
    db.add(book)
    db.commit()
    db.refresh(book)
    return serialize_book(db, book)


@router.delete("/{book_id}", response_model=MessageResponse)
def delete_book(
    book_id: int,
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
):
    book = get_user_book(db, current_user.id, book_id)
    now = datetime.now(UTC)
    book.deleted_at = now
    for chapter in book.chapters:
        chapter.deleted_at = now
    db.add(book)
    db.commit()
    return MessageResponse(message="Book deleted")
