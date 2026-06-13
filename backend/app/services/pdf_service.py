from pathlib import Path
from typing import Any
import html
import logging
import requests
from tempfile import NamedTemporaryFile

from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.platypus import PageBreak, Paragraph, SimpleDocTemplate, Spacer, Flowable
from reportlab.pdfgen import canvas
from sqlalchemy import select
from sqlalchemy.orm import Session

try:
    from PIL import Image as PILImage
except ImportError:
    PILImage = None

from app.core.config import settings
from app.models.book import Book
from app.models.chapter import Chapter
from app.models.export_job import ExportJob

logger = logging.getLogger(__name__)


class NumberedCanvas(canvas.Canvas):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self._saved_page_states = []

    def showPage(self):
        self._saved_page_states.append(dict(self.__dict__))
        self._startPage()

    def save(self):
        num_pages = len(self._saved_page_states)
        for state in self._saved_page_states:
            self.__dict__.update(state)
            self.draw_page_decorations(num_pages)
            super().showPage()
        super().save()

    def draw_page_decorations(self, page_count):
        # Don't draw headers/footers on the cover page (page 1)
        if self._pageNumber == 1:
            return
        
        self.saveState()
        self.setFont("Helvetica-Bold", 8)
        self.setFillColorCMYK(0, 0, 0, 0.6)
        
        # Header (Top)
        self.drawString(54, 792 - 36, "CuddleBook — Captured Memories")
        self.setStrokeColorCMYK(0, 0, 0, 0.15)
        self.setLineWidth(0.5)
        self.line(54, 792 - 42, 595 - 54, 792 - 42)
        
        # Footer (Bottom)
        self.setFont("Helvetica", 9)
        page_text = f"Page {self._pageNumber} of {page_count}"
        self.drawRightString(595 - 54, 36, page_text)
        self.drawString(54, 36, "Confidential & Personal")
        self.line(54, 46, 595 - 54, 46)
        
        self.restoreState()


class PageRecordFlowable(Flowable):
    def __init__(self, callback, key):
        super().__init__()
        self.callback = callback
        self.key = key

    def draw(self):
        self.callback(self.key, self.canv._pageNumber)


def load_pdf_image(url_or_path: str, user_id: int):
    local_path = None
    if url_or_path.startswith("http://") or url_or_path.startswith("https://"):
        try:
            response = requests.get(url_or_path, timeout=10)
            if response.status_code == 200:
                ext = Path(url_or_path).suffix or ".jpg"
                if "?" in ext:
                    ext = ext.split("?")[0]
                with NamedTemporaryFile(suffix=ext, delete=False) as temp_file:
                    temp_file.write(response.content)
                    local_path = temp_file.name
        except Exception as e:
            logger.error("Failed to download image %s: %s", url_or_path, e)
            return None
    else:
        # Local file path helper
        p = Path(url_or_path)
        if p.exists():
            local_path = str(p)
        else:
            # Maybe it is relative to the root upload folder?
            p_alt = Path(settings.upload_dir).parent.parent / p
            if p_alt.exists():
                local_path = str(p_alt)
            else:
                p_alt2 = Path(".") / p
                if p_alt2.exists():
                    local_path = str(p_alt2)
            
    if not local_path:
        return None
        
    try:
        from reportlab.platypus import Image as RLImage
        if PILImage:
            with PILImage.open(local_path) as img:
                width, height = img.size
            
            max_width = 400
            if width > max_width:
                height = int(height * (max_width / width))
                width = max_width
            return RLImage(local_path, width=width, height=height)
        else:
            return RLImage(local_path, width=300, height=225)
    except Exception as e:
        logger.error("Failed to load image flowable from %s: %s", local_path, e)
        return None


def delta_to_flowables(content: dict[str, Any] | None, styles: Any, user_id: int) -> list[Flowable]:
    if not content or not isinstance(content, dict):
        return []
        
    ops = content.get("ops", [])
    if not ops:
        return []
        
    flowables = []
    
    # 1. Group ops into lines.
    lines = []
    current_line_runs = []
    
    for op in ops:
        insert = op.get("insert")
        attributes = op.get("attributes", {})
        
        if isinstance(insert, str):
            parts = insert.split("\n")
            for i, part in enumerate(parts):
                if i > 0:
                    lines.append((current_line_runs, attributes))
                    current_line_runs = []
                if part:
                    current_line_runs.append({
                        "text": part,
                        "attributes": attributes
                    })
        elif isinstance(insert, dict):
            current_line_runs.append({
                "embed": insert,
                "attributes": attributes
            })
            
    if current_line_runs:
        lines.append((current_line_runs, {}))
        
    # 2. Process each line into flowables.
    for runs, block_attrs in lines:
        embeds = [run for run in runs if "embed" in run]
        
        if embeds:
            for embed_run in embeds:
                embed = embed_run["embed"]
                if "image" in embed:
                    image_url = embed["image"]
                    caption = embed_run["attributes"].get("caption") or ""
                    
                    image_flowable = load_pdf_image(image_url, user_id)
                    if image_flowable:
                        flowables.append(image_flowable)
                        if caption:
                            flowables.append(Paragraph(html.escape(caption), styles["BlockQuote"]))
                            flowables.append(Spacer(1, 6))
                        else:
                            flowables.append(Spacer(1, 8))
            continue
            
        paragraph_text = ""
        for run in runs:
            text = run.get("text", "")
            run_attrs = run.get("attributes", {})
            run_text = html.escape(text)
            
            if run_attrs.get("bold"):
                run_text = f"<b>{run_text}</b>"
            if run_attrs.get("italic"):
                run_text = f"<i>{run_text}</i>"
            if run_attrs.get("underline"):
                run_text = f"<u>{run_text}</u>"
            
            paragraph_text += run_text
            
        if not paragraph_text.strip():
            flowables.append(Spacer(1, 6))
            continue
            
        style = styles["BodyText"]
        if "header" in block_attrs:
            header_level = block_attrs["header"]
            if header_level == 1:
                style = styles["Heading1"]
            elif header_level == 2:
                style = styles["Heading2"]
        elif block_attrs.get("blockquote"):
            style = styles["BlockQuote"]
        elif "list" in block_attrs:
            list_type = block_attrs["list"]
            if list_type == "bullet":
                paragraph_text = f"&bull; {paragraph_text}"
                style = styles["BodyText"]
            elif list_type == "ordered":
                paragraph_text = f"1. {paragraph_text}"
                style = styles["BodyText"]
                
        flowables.append(Paragraph(paragraph_text, style))
        flowables.append(Spacer(1, 6))
        
    return flowables


class PdfService:
    def __init__(self, db: Session) -> None:
        self.db = db

    def create_job(self, *, user_id: int, book: Book) -> ExportJob:
        job = ExportJob(user_id=user_id, book_id=book.id, status="pending")
        self.db.add(job)
        self.db.commit()
        self.db.refresh(job)
        return job

    def generate(self, job_id: int) -> None:
        job = self.db.get(ExportJob, job_id)
        if job is None:
            return

        try:
            book = self.db.get(Book, job.book_id)
            if book is None:
                raise ValueError("Book not found")

            export_dir = Path(settings.export_dir)
            export_dir.mkdir(parents=True, exist_ok=True)
            file_path = export_dir / f"book-{book.id}-job-{job.id}.pdf"

            styles = getSampleStyleSheet()
            
            # Setup custom premium styles
            if "BlockQuote" not in styles:
                styles.add(ParagraphStyle(
                    name="BlockQuote",
                    parent=styles["Normal"],
                    leftIndent=24,
                    rightIndent=24,
                    textColor="gray",
                    fontName="Helvetica-Oblique",
                    spaceBefore=8,
                    spaceAfter=8
                ))
            
            # Record page numbers for chapters (key: chapter_id -> value: page_number)
            page_map = {}
            def record_page(chapter_id, page_num):
                page_map[chapter_id] = page_num

            # Fetch chapters
            chapters = self.db.scalars(
                select(Chapter)
                .where(Chapter.book_id == book.id, Chapter.deleted_at.is_(None))
                .order_by(Chapter.chapter_number)
            ).all()

            # We build twice: first pass to capture chapter page numbers, second pass to build with final Table of Contents
            for pass_num in (1, 2):
                story = []

                # Cover Page
                story.append(Spacer(1, 100))
                story.append(Paragraph(book.title, styles["Title"]))
                if book.description:
                    story.append(Spacer(1, 12))
                    story.append(Paragraph(book.description, styles["Normal"]))
                
                story.append(Spacer(1, 30))
                story.append(Paragraph(f"Written by <b>{book.user.name}</b>", styles["Normal"]))
                
                if book.cover_url:
                    story.append(Spacer(1, 40))
                    cover_flowable = load_pdf_image(book.cover_url, book.user_id)
                    if cover_flowable:
                        story.append(cover_flowable)
                
                story.append(PageBreak())

                # Table of Contents
                story.append(Paragraph("Table of Contents", styles["Heading1"]))
                story.append(Spacer(1, 16))
                
                for chapter in chapters:
                    page_num_str = str(page_map.get(chapter.id, "??"))
                    toc_line = f"Chapter {chapter.chapter_number}: {chapter.title}  . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . .  {page_num_str}"
                    story.append(Paragraph(toc_line, styles["Normal"]))
                    story.append(Spacer(1, 8))
                
                story.append(PageBreak())

                # Chapters
                for chapter in chapters:
                    # Record page number where chapter starts
                    story.append(PageRecordFlowable(record_page, chapter.id))
                    
                    story.append(Paragraph(f"Chapter {chapter.chapter_number}: {chapter.title}", styles["Heading1"]))
                    story.append(Spacer(1, 12))
                    
                    chapter_flowables = delta_to_flowables(chapter.content, styles, book.user_id)
                    story.extend(chapter_flowables)
                    
                    if chapter.summary:
                        story.append(Spacer(1, 16))
                        story.append(Paragraph(f"<b>Summary:</b> {chapter.summary}", styles["BlockQuote"]))
                    
                    story.append(PageBreak())

                # Ending Page
                story.append(Spacer(1, 150))
                story.append(Paragraph("Created with CuddleBook", styles["Title"]))
                story.append(Spacer(1, 12))
                story.append(Paragraph("<i>Every memory counts, and every book preserves a piece of your heart.</i>", styles["Normal"]))

                # Build PDF
                document = SimpleDocTemplate(
                    str(file_path),
                    pagesize=A4,
                    leftMargin=54,
                    rightMargin=54,
                    topMargin=54,
                    bottomMargin=54,
                    title=book.title,
                    author=book.user.name
                )
                document.build(story, canvasmaker=NumberedCanvas)

            job.status = "completed"
            job.file_path = str(file_path)
            job.error = None
        except Exception as exc:
            logger.exception("Error generating PDF:")
            job.status = "failed"
            job.error = str(exc)

        self.db.add(job)
        self.db.commit()
