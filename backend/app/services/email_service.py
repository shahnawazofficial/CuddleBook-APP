import logging
import smtplib
from email.message import EmailMessage

from app.core.config import settings

logger = logging.getLogger(__name__)


class EmailService:
    def send_password_reset(self, *, email: str, reset_token: str) -> None:
        reset_link = f"cuddlebook://reset-password?token={reset_token}"
        if not settings.smtp_host:
            logger.info("Password reset requested for %s with link %s", email, reset_link)
            return

        message = EmailMessage()
        message["Subject"] = "Reset your CuddleBook password"
        message["From"] = settings.smtp_from_email
        message["To"] = email
        message.set_content(f"Use this link to reset your CuddleBook password: {reset_link}")

        with smtplib.SMTP(settings.smtp_host, settings.smtp_port) as smtp:
            smtp.starttls()
            if settings.smtp_username and settings.smtp_password:
                smtp.login(settings.smtp_username, settings.smtp_password)
            smtp.send_message(message)
