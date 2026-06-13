from pydantic import BaseModel, EmailStr, Field

from app.schemas.user import UserRead


class ProfileUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=120)
    avatar_url: str | None = Field(default=None, max_length=1024)


class ProfileStats(BaseModel):
    books_created: int
    chapters_written: int
    tasks_completed: int


class ProfileRead(BaseModel):
    user: UserRead
    stats: ProfileStats
