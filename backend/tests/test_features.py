from fastapi.testclient import TestClient


def auth_headers(client: TestClient) -> dict[str, str]:
    response = client.post(
        "/api/v1/auth/register",
        json={"name": "Aisha", "email": "features@example.com", "password": "password123"},
    )
    token = response.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


def create_book_and_chapter(client: TestClient, headers: dict[str, str]) -> tuple[int, int]:
    book_response = client.post("/api/v1/books", headers=headers, json={"title": "My Life", "description": "Notes"})
    assert book_response.status_code == 201
    book_id = book_response.json()["id"]

    chapter_response = client.post(
        f"/api/v1/books/{book_id}/chapters",
        headers=headers,
        json={"title": "Dal Lake", "content": {"ops": [{"insert": "A quiet morning in Srinagar.\n"}]}},
    )
    assert chapter_response.status_code == 201
    return book_id, chapter_response.json()["id"]


def test_books_chapters_home_search_and_ai(client: TestClient) -> None:
    headers = auth_headers(client)
    book_id, chapter_id = create_book_and_chapter(client, headers)

    books_response = client.get("/api/v1/books", headers=headers)
    assert books_response.status_code == 200
    assert books_response.json()[0]["chapter_count"] == 1

    chapter_response = client.patch(
        f"/api/v1/chapters/{chapter_id}",
        headers=headers,
        json={"summary": "A morning memory by the lake."},
    )
    assert chapter_response.status_code == 200

    home_response = client.get("/api/v1/home/summary", headers=headers)
    assert home_response.status_code == 200
    assert home_response.json()["stats"]["total_books"] == 1

    search_response = client.get("/api/v1/search?q=Srinagar", headers=headers)
    assert search_response.status_code == 200
    assert search_response.json()[0]["chapter_id"] == chapter_id

    ai_response = client.post("/api/v1/ai/titles", headers=headers, json={"content": {"ops": [{"insert": "A quiet morning"}]}})
    assert ai_response.status_code == 200
    assert len(ai_response.json()["titles"]) >= 3


def test_tasks_moods_images_profile_and_pdf(client: TestClient) -> None:
    headers = auth_headers(client)
    book_id, chapter_id = create_book_and_chapter(client, headers)

    task_response = client.post("/api/v1/tasks", headers=headers, json={"title": "Write tonight", "priority": "high"})
    assert task_response.status_code == 201
    complete_response = client.post(f"/api/v1/tasks/{task_response.json()['id']}/complete", headers=headers)
    assert complete_response.status_code == 200
    assert complete_response.json()["status"] == "done"

    mood_response = client.put("/api/v1/moods/daily", headers=headers, json={"mood": "calm", "date": "2026-06-13"})
    assert mood_response.status_code == 200

    image_response = client.post(
        "/api/v1/images",
        headers=headers,
        json={"chapter_id": chapter_id, "url": "https://example.com/lake.jpg", "caption": "Dal Lake"},
    )
    assert image_response.status_code == 201
    assert image_response.json()["book_id"] == book_id

    profile_response = client.get("/api/v1/profile", headers=headers)
    assert profile_response.status_code == 200
    assert profile_response.json()["stats"]["tasks_completed"] == 1

    pdf_response = client.post(f"/api/v1/pdf/books/{book_id}/generate", headers=headers)
    assert pdf_response.status_code == 202
    job_response = client.get(f"/api/v1/pdf/jobs/{pdf_response.json()['id']}", headers=headers)
    assert job_response.status_code == 200
    assert job_response.json()["status"] in {"pending", "completed", "failed"}
