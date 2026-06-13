from datetime import datetime
from enum import StrEnum

from pydantic import BaseModel, ConfigDict, Field


class TaskPriority(StrEnum):
    low = "low"
    medium = "medium"
    high = "high"


class TaskStatus(StrEnum):
    pending = "pending"
    done = "done"


class TaskCreate(BaseModel):
    title: str = Field(min_length=1, max_length=240)
    note: str | None = None
    priority: TaskPriority = TaskPriority.medium
    deadline: datetime | None = None
    reminder_offset: int | None = None


class TaskUpdate(BaseModel):
    title: str | None = Field(default=None, min_length=1, max_length=240)
    note: str | None = None
    priority: TaskPriority | None = None
    deadline: datetime | None = None
    status: TaskStatus | None = None
    reminder_offset: int | None = None


class TaskRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    title: str
    note: str | None
    priority: str
    deadline: datetime | None
    status: str
    reminder_offset: int | None
    created_at: datetime
