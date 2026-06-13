from typing import Any

from pydantic import BaseModel, Field


class AiTextRequest(BaseModel):
    text: str = Field(min_length=1)


class AiTitleRequest(BaseModel):
    content: dict[str, Any] | str


class AiTextResponse(BaseModel):
    result: str
    provider: str


class AiTitlesResponse(BaseModel):
    titles: list[str]
    provider: str
