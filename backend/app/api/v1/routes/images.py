from pathlib import Path
from typing import Annotated
from uuid import uuid4

from fastapi import APIRouter, Depends, File, Form, UploadFile, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.api.v1.routes.chapters import get_user_chapter
from app.core.config import settings
from app.core.exceptions import AppError
from app.db.session import get_db
from app.models.book import Book
from app.models.chapter import Chapter
from app.models.image import Image
from app.models.user import User
from app.schemas.image import ImageCreate, ImageRead

router = APIRouter()


def enrich_image(image: Image) -> ImageRead:
    return ImageRead.model_validate(image).model_copy(
        update={
            "book_id": image.chapter.book_id if image.chapter else None,
            "chapter_title": image.chapter.title if image.chapter else None,
            "book_title": image.chapter.book.title if image.chapter and image.chapter.book else None,
        }
    )


@router.get("", response_model=list[ImageRead])
def list_images(current_user: Annotated[User, Depends(get_current_user)], db: Annotated[Session, Depends(get_db)]):
    images = db.scalars(select(Image).where(Image.user_id == current_user.id).order_by(Image.created_at.desc())).all()
    return [enrich_image(image) for image in images]


@router.post("", response_model=ImageRead, status_code=status.HTTP_201_CREATED)
def register_image(
    payload: ImageCreate,
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
):
    get_user_chapter(db, current_user.id, payload.chapter_id)
    image = Image(chapter_id=payload.chapter_id, user_id=current_user.id, url=payload.url, caption=payload.caption)
    db.add(image)
    db.commit()
    db.refresh(image)
    return enrich_image(image)


@router.post("/upload", response_model=ImageRead, status_code=status.HTTP_201_CREATED)
def upload_image(
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
    chapter_id: int = Form(...),
    caption: str | None = Form(default=None),
    file: UploadFile = File(...),
):
    get_user_chapter(db, current_user.id, chapter_id)
    extension = Path(file.filename or "").suffix.lower() or ".jpg"
    if extension not in {".jpg", ".jpeg", ".png", ".webp"}:
        raise AppError("Unsupported image type", status.HTTP_400_BAD_REQUEST)

    upload_dir = Path(settings.upload_dir) / str(current_user.id)
    upload_dir.mkdir(parents=True, exist_ok=True)
    filename = f"{uuid4().hex}{extension}"
    destination = upload_dir / filename
    with destination.open("wb") as output:
        while chunk := file.file.read(1024 * 1024):
            output.write(chunk)

    image = Image(chapter_id=chapter_id, user_id=current_user.id, url=str(destination), caption=caption)
    db.add(image)
    db.commit()
    db.refresh(image)
    return enrich_image(image)


@router.get("/by-book/{book_id}", response_model=list[ImageRead])
def images_by_book(
    book_id: int,
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
):
    images = db.scalars(
        select(Image)
        .join(Chapter)
        .join(Book)
        .where(Image.user_id == current_user.id, Book.id == book_id, Book.user_id == current_user.id)
        .order_by(Image.created_at.desc())
    ).all()
    return [enrich_image(image) for image in images]
