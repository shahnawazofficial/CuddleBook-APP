from datetime import datetime
from typing import TYPE_CHECKING, Any

from sqlalchemy import DateTime, ForeignKey, String, Text, UniqueConstraint, func
from sqlalchemy.dialects import postgresql
from sqlalchemy.orm import Mapped, mapped_column, relationship
from sqlalchemy.types import JSON

from app.db.base import Base

if TYPE_CHECKING:
    from app.models.book import Book
    from app.models.image import Image
    from app.models.mood import Mood


json_content_type = JSON().with_variant(postgresql.JSONB(astext_type=Text()), "postgresql")


class Chapter(Base):
    __tablename__ = "chapters"
    __table_args__ = (UniqueConstraint("book_id", "chapter_number", name="uq_chapters_book_number"),)

    id: Mapped[int] = mapped_column(primary_key=True)
    book_id: Mapped[int] = mapped_column(ForeignKey("books.id", ondelete="CASCADE"), index=True)
    chapter_number: Mapped[int]
    title: Mapped[str] = mapped_column(String(240))
    content: Mapped[dict[str, Any]] = mapped_column(json_content_type, default=dict)
    summary: Mapped[str | None] = mapped_column(Text())
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())
    deleted_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))

    book: Mapped["Book"] = relationship(back_populates="chapters")
    images: Mapped[list["Image"]] = relationship(back_populates="chapter", cascade="all, delete-orphan")
    moods: Mapped[list["Mood"]] = relationship(back_populates="chapter")
