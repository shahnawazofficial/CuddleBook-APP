from datetime import date
from enum import StrEnum

from pydantic import BaseModel, ConfigDict


class MoodValue(StrEnum):
    happy = "happy"
    calm = "calm"
    sad = "sad"
    angry = "angry"
    tired = "tired"


class MoodUpsert(BaseModel):
    mood: MoodValue
    date: date
    chapter_id: int | None = None


class MoodRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    mood: str
    date: date
    chapter_id: int | None


class MoodStats(BaseModel):
    total: int
    distribution: dict[str, int]
