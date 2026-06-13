from datetime import datetime
from typing import Any

from pydantic import BaseModel, ConfigDict, Field


class ChapterCreate(BaseModel):
    title: str = Field(min_length=1, max_length=240)
    content: dict[str, Any] = Field(default_factory=dict)


class ChapterUpdate(BaseModel):
    title: str | None = Field(default=None, min_length=1, max_length=240)
    content: dict[str, Any] | None = None
    summary: str | None = None


class ChapterReorderItem(BaseModel):
    id: int
    chapter_number: int = Field(gt=0)


class ChapterRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    book_id: int
    chapter_number: int
    title: str
    content: dict[str, Any]
    summary: str | None
    created_at: datetime
    updated_at: datetime
