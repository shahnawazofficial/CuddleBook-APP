from fastapi import APIRouter

from app.api.v1.routes import ai, auth, books, chapters, home, images, moods, pdf, profile, search, tasks

api_router = APIRouter()
api_router.include_router(auth.router, prefix="/auth", tags=["auth"])
api_router.include_router(home.router, prefix="/home", tags=["home"])
api_router.include_router(books.router, prefix="/books", tags=["books"])
api_router.include_router(chapters.router, tags=["chapters"])
api_router.include_router(images.router, prefix="/images", tags=["images"])
api_router.include_router(ai.router, prefix="/ai", tags=["ai"])
api_router.include_router(moods.router, prefix="/moods", tags=["moods"])
api_router.include_router(tasks.router, prefix="/tasks", tags=["tasks"])
api_router.include_router(pdf.router, prefix="/pdf", tags=["pdf"])
api_router.include_router(search.router, prefix="/search", tags=["search"])
api_router.include_router(profile.router, prefix="/profile", tags=["profile"])
