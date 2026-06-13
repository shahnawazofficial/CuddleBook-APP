from typing import Any


def quill_plain_text(content: dict[str, Any] | str | None) -> str:
    if content is None:
        return ""
    if isinstance(content, str):
        return content

    pieces: list[str] = []
    for op in content.get("ops", []):
        insert = op.get("insert")
        if isinstance(insert, str):
            pieces.append(insert)
        elif isinstance(insert, dict) and "image" in insert:
            pieces.append("[image]")
    return "".join(pieces).strip()


def snippet_for(text: str, query: str, size: int = 160) -> str:
    lower_text = text.lower()
    lower_query = query.lower()
    index = lower_text.find(lower_query)
    if index < 0:
        return text[:size]
    start = max(index - size // 3, 0)
    end = min(start + size, len(text))
    return text[start:end]
