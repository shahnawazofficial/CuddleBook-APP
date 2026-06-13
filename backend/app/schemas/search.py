from pydantic import BaseModel


class SearchResult(BaseModel):
    book_id: int
    book_title: str
    chapter_id: int
    chapter_title: str
    snippet: str
