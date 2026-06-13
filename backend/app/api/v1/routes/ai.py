from typing import Annotated

from fastapi import APIRouter, Depends

from app.api.deps import get_current_user
from app.core.rate_limit import ai_rate_limiter
from app.models.user import User
from app.schemas.ai import AiTextRequest, AiTextResponse, AiTitleRequest, AiTitlesResponse
from app.services.ai_service import AiService
from app.services.content_service import quill_plain_text

router = APIRouter()


@router.post("/fix-grammar", response_model=AiTextResponse)
def fix_grammar(payload: AiTextRequest, current_user: Annotated[User, Depends(get_current_user)]):
    ai_rate_limiter.check_rate_limit(current_user.id)
    service = AiService()
    return AiTextResponse(result=service.fix_grammar(payload.text), provider=service.provider)


@router.post("/story-mode", response_model=AiTextResponse)
def story_mode(payload: AiTextRequest, current_user: Annotated[User, Depends(get_current_user)]):
    ai_rate_limiter.check_rate_limit(current_user.id)
    service = AiService()
    return AiTextResponse(result=service.story_mode(payload.text), provider=service.provider)


@router.post("/titles", response_model=AiTitlesResponse)
def title_suggestions(payload: AiTitleRequest, current_user: Annotated[User, Depends(get_current_user)]):
    ai_rate_limiter.check_rate_limit(current_user.id)
    service = AiService()
    return AiTitlesResponse(titles=service.title_suggestions(payload.content), provider=service.provider)


@router.post("/summary", response_model=AiTextResponse)
def chapter_summary(payload: AiTitleRequest, current_user: Annotated[User, Depends(get_current_user)]):
    ai_rate_limiter.check_rate_limit(current_user.id)
    service = AiService()
    return AiTextResponse(result=service.chapter_summary(quill_plain_text(payload.content)), provider=service.provider)
