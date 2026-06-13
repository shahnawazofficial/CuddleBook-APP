from datetime import date
from typing import TYPE_CHECKING

from sqlalchemy import Date, ForeignKey, String, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base

if TYPE_CHECKING:
    from app.models.chapter import Chapter
    from app.models.user import User


class Mood(Base):
    __tablename__ = "moods"
    __table_args__ = (UniqueConstraint("user_id", "date", "chapter_id", name="uq_moods_user_date_chapter"),)

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    chapter_id: Mapped[int | None] = mapped_column(ForeignKey("chapters.id", ondelete="SET NULL"), index=True)
    mood: Mapped[str] = mapped_column(String(40))
    date: Mapped[date] = mapped_column(Date(), index=True)

    user: Mapped["User"] = relationship(back_populates="moods")
    chapter: Mapped["Chapter | None"] = relationship(back_populates="moods")
