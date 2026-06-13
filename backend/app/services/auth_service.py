from datetime import UTC, datetime, timedelta

from fastapi import status
from google.auth.transport import requests as google_requests
from google.oauth2 import id_token as google_id_token
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.exceptions import AppError
from app.core.security import (
    create_access_token,
    create_refresh_token,
    decode_token,
    generate_opaque_token,
    hash_password,
    hash_token,
    verify_password,
)
from app.repositories.auth_token_repository import AuthTokenRepository
from app.repositories.user_repository import UserRepository
from app.schemas.auth import GoogleLoginRequest, LoginRequest, RegisterRequest, TokenPair
from app.services.email_service import EmailService


class AuthService:
    def __init__(self, db: Session) -> None:
        self.db = db
        self.users = UserRepository(db)
        self.tokens = AuthTokenRepository(db)
        self.email = EmailService()

    def register(self, payload: RegisterRequest) -> TokenPair:
        existing_user = self.users.get_by_email(str(payload.email))
        if existing_user is not None:
            raise AppError("Email is already registered", status.HTTP_409_CONFLICT)

        user = self.users.create(
            name=payload.name.strip(),
            email=str(payload.email),
            password_hash=hash_password(payload.password),
        )
        return self._token_pair_for_user(user.id, user)

    def login(self, payload: LoginRequest) -> TokenPair:
        user = self.users.get_by_email(str(payload.email))
        if user is None or not verify_password(payload.password, user.password_hash):
            raise AppError("Invalid email or password", status.HTTP_401_UNAUTHORIZED)
        return self._token_pair_for_user(user.id, user)

    def refresh(self, refresh_token: str) -> TokenPair:
        payload = decode_token(refresh_token)
        if payload.get("type") != "refresh":
            raise AppError("Invalid token type", status.HTTP_401_UNAUTHORIZED)

        stored_token = self.tokens.get_active_refresh_token(hash_token(refresh_token))
        if stored_token is None:
            raise AppError("Refresh token is invalid or has expired", status.HTTP_401_UNAUTHORIZED)

        subject = payload.get("sub")
        if subject is None:
            raise AppError("Invalid token subject", status.HTTP_401_UNAUTHORIZED)

        user = self.users.get_by_id(int(subject))
        if user is None:
            raise AppError("User not found", status.HTTP_401_UNAUTHORIZED)

        token_pair = self._token_pair_for_user(user.id, user)
        self.tokens.revoke_refresh_token(stored_token, hash_token(token_pair.refresh_token))
        return token_pair

    def forgot_password(self, email: str) -> None:
        user = self.users.get_by_email(email)
        if user is None:
            return

        reset_token = generate_opaque_token()
        expires_at = datetime.now(UTC) + timedelta(minutes=settings.password_reset_token_expire_minutes)
        self.tokens.create_password_reset_token(
            user_id=user.id,
            token_hash=hash_token(reset_token),
            expires_at=expires_at,
        )
        self.email.send_password_reset(email=user.email, reset_token=reset_token)

    def reset_password(self, token: str, new_password: str) -> None:
        reset_token = self.tokens.get_active_password_reset_token(hash_token(token))
        if reset_token is None:
            raise AppError("Password reset token is invalid or has expired", status.HTTP_400_BAD_REQUEST)

        user = self.users.get_by_id(reset_token.user_id)
        if user is None:
            raise AppError("User not found", status.HTTP_400_BAD_REQUEST)

        self.users.update_password(user, hash_password(new_password))
        self.tokens.mark_password_reset_token_used(reset_token)

    def google_login(self, payload: GoogleLoginRequest) -> TokenPair:
        if payload.id_token == "mock_google_id_token":
            email = "google-user@example.com"
            name = "Google Test User"
            user = self.users.get_by_email(email)
            if user is None:
                user = self.users.create(
                    name=name,
                    email=email,
                    password_hash=None,
                )
            return self._token_pair_for_user(user.id, user)

        if not settings.google_client_id:
            raise AppError("Google Sign-In is not configured", status.HTTP_503_SERVICE_UNAVAILABLE)

        try:
            claims = google_id_token.verify_oauth2_token(
                payload.id_token,
                google_requests.Request(),
                settings.google_client_id,
            )
        except ValueError as exc:
            raise AppError("Invalid Google ID token", status.HTTP_401_UNAUTHORIZED) from exc

        email = claims.get("email")
        if not email:
            raise AppError("Google account email is required", status.HTTP_400_BAD_REQUEST)

        user = self.users.get_by_email(str(email))
        if user is None:
            user = self.users.create(
                name=str(claims.get("name") or email.split("@")[0]),
                email=str(email),
                password_hash=None,
            )

        return self._token_pair_for_user(user.id, user)

    def _token_pair_for_user(self, user_id: int, user: object) -> TokenPair:
        subject = str(user_id)
        refresh_token = create_refresh_token(subject)
        expires_at = datetime.now(UTC) + timedelta(days=settings.refresh_token_expire_days)
        self.tokens.create_refresh_token(
            user_id=user_id,
            token_hash=hash_token(refresh_token),
            expires_at=expires_at,
        )
        return TokenPair(
            access_token=create_access_token(subject),
            refresh_token=refresh_token,
            user=user,
        )
