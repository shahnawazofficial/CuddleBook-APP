from pathlib import Path
from typing import Annotated

from fastapi import APIRouter, BackgroundTasks, Depends, status
from fastapi.responses import FileResponse
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.api.v1.routes.books import get_user_book
from app.core.exceptions import AppError
from app.db.session import get_db
from app.models.export_job import ExportJob
from app.models.user import User
from app.schemas.pdf import ExportJobRead
from app.services.pdf_service import PdfService

router = APIRouter()


@router.post("/books/{book_id}/generate", response_model=ExportJobRead, status_code=status.HTTP_202_ACCEPTED)
def generate_book_pdf(
    book_id: int,
    background_tasks: BackgroundTasks,
    current_user: Annotated[User, Depends(get_current_user)],
    db: Annotated[Session, Depends(get_db)],
):
    book = get_user_book(db, current_user.id, book_id)
    service = PdfService(db)
    job = service.create_job(user_id=current_user.id, book=book)
    background_tasks.add_task(service.generate, job.id)
    return job


@router.get("/jobs/{job_id}", response_model=ExportJobRead)
def get_export_job(job_id: int, current_user: Annotated[User, Depends(get_current_user)], db: Annotated[Session, Depends(get_db)]):
    job = db.get(ExportJob, job_id)
    if job is None or job.user_id != current_user.id:
        raise AppError("Export job not found", status.HTTP_404_NOT_FOUND)
    return job


@router.get("/jobs/{job_id}/download")
def download_export(job_id: int, current_user: Annotated[User, Depends(get_current_user)], db: Annotated[Session, Depends(get_db)]):
    job = db.get(ExportJob, job_id)
    if job is None or job.user_id != current_user.id:
        raise AppError("Export job not found", status.HTTP_404_NOT_FOUND)
    if job.status != "completed" or not job.file_path or not Path(job.file_path).exists():
        raise AppError("Export is not ready", status.HTTP_409_CONFLICT)
    return FileResponse(job.file_path, media_type="application/pdf", filename=f"cuddlebook-{job.book_id}.pdf")
