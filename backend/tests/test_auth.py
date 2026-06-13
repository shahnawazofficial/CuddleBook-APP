from fastapi.testclient import TestClient

from app.services.email_service import EmailService


def test_register_login_refresh_and_me(client: TestClient) -> None:
    register_response = client.post(
        "/api/v1/auth/register",
        json={"name": "Aisha", "email": "aisha@example.com", "password": "password123"},
    )
    assert register_response.status_code == 201
    register_body = register_response.json()
    assert register_body["token_type"] == "bearer"
    assert register_body["user"]["email"] == "aisha@example.com"
    assert register_body["access_token"]
    assert register_body["refresh_token"]

    me_response = client.get(
        "/api/v1/auth/me",
        headers={"Authorization": f"Bearer {register_body['access_token']}"},
    )
    assert me_response.status_code == 200
    assert me_response.json()["name"] == "Aisha"

    login_response = client.post(
        "/api/v1/auth/login",
        json={"email": "aisha@example.com", "password": "password123"},
    )
    assert login_response.status_code == 200
    assert login_response.json()["user"]["id"] == register_body["user"]["id"]

    refresh_response = client.post(
        "/api/v1/auth/refresh",
        json={"refresh_token": register_body["refresh_token"]},
    )
    assert refresh_response.status_code == 200
    assert refresh_response.json()["access_token"]

    reused_refresh_response = client.post(
        "/api/v1/auth/refresh",
        json={"refresh_token": register_body["refresh_token"]},
    )
    assert reused_refresh_response.status_code == 401


def test_register_rejects_duplicate_email(client: TestClient) -> None:
    payload = {"name": "Aisha", "email": "aisha@example.com", "password": "password123"}
    assert client.post("/api/v1/auth/register", json=payload).status_code == 201

    duplicate_response = client.post("/api/v1/auth/register", json=payload)
    assert duplicate_response.status_code == 409


def test_login_rejects_bad_password(client: TestClient) -> None:
    client.post(
        "/api/v1/auth/register",
        json={"name": "Aisha", "email": "aisha@example.com", "password": "password123"},
    )

    response = client.post(
        "/api/v1/auth/login",
        json={"email": "aisha@example.com", "password": "wrongpassword"},
    )
    assert response.status_code == 401


def test_forgot_password_does_not_disclose_unknown_email(client: TestClient) -> None:
    response = client.post("/api/v1/auth/forgot-password", json={"email": "missing@example.com"})
    assert response.status_code == 202


def test_password_reset_changes_password(client: TestClient, monkeypatch) -> None:
    sent_tokens: list[str] = []

    def capture_reset_email(self: EmailService, *, email: str, reset_token: str) -> None:
        sent_tokens.append(reset_token)

    monkeypatch.setattr(EmailService, "send_password_reset", capture_reset_email)
    client.post(
        "/api/v1/auth/register",
        json={"name": "Aisha", "email": "aisha@example.com", "password": "password123"},
    )

    forgot_response = client.post("/api/v1/auth/forgot-password", json={"email": "aisha@example.com"})
    assert forgot_response.status_code == 202
    assert sent_tokens

    reset_response = client.post(
        "/api/v1/auth/reset-password",
        json={"token": sent_tokens[0], "new_password": "newpassword123"},
    )
    assert reset_response.status_code == 200

    old_login_response = client.post(
        "/api/v1/auth/login",
        json={"email": "aisha@example.com", "password": "password123"},
    )
    assert old_login_response.status_code == 401

    new_login_response = client.post(
        "/api/v1/auth/login",
        json={"email": "aisha@example.com", "password": "newpassword123"},
    )
    assert new_login_response.status_code == 200


def test_google_login_requires_configuration(client: TestClient) -> None:
    response = client.post("/api/v1/auth/google", json={"id_token": "fake-token"})
    assert response.status_code == 503
