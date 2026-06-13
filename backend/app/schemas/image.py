from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field


class ImageCreate(BaseModel):
    chapter_id: int
    url: str = Field(min_length=1, max_length=1024)
    caption: str | None = Field(default=None, max_length=500)


class ImageRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    chapter_id: int
    user_id: int
    url: str
    caption: str | None
    created_at: datetime
    book_id: int | None = None
    chapter_title: str | None = None
    book_title: str | None = None
