# CuddleBook 📖

> **AI-powered personal journaling** — Turn your diary entries into beautifully organized digital books with AI grammar fixes, story mode, and PDF export.

[![Deploy to DO](https://www.deploytodo.com/do-btn-blue.svg)](https://cloud.digitalocean.com/apps/new?repo=https://github.com/shahnawazofficial/CuddleBook-APP/tree/main)

---

## Tech Stack

| Layer | Technology |
|---|---|
| **Backend** | FastAPI 0.115, SQLAlchemy 2, Alembic, Pydantic v2, JWT |
| **Database** | PostgreSQL 16 (prod) / SQLite (local dev) |
| **AI** | Google Gemini 1.5 Flash (with OpenAI fallback) |
| **Mobile** | Flutter 3.x, Riverpod, GoRouter, Dio |
| **Auth** | JWT access/refresh tokens + Google OAuth |
| **PDF** | ReportLab — full book export with TOC |

---

## 🚀 Production Deployment (DigitalOcean)

### 1 — Prerequisites
- DigitalOcean account
- `doctl` CLI installed: `brew install doctl` or [download](https://docs.digitalocean.com/reference/doctl/how-to/install/)

### 2 — Deploy Backend
```bash
# Authenticate
doctl auth init

# Create the App from spec
doctl apps create --spec .do/app.yaml
```

Or click the **Deploy to DO** button above to deploy via the web UI.

### 3 — Get your live API URL
After deploy, go to:
> DigitalOcean → Apps → cuddlebook-backend → **Live URL**

It will look like: `https://cuddlebook-backend-xxxxx.ondigitalocean.app`

### 4 — Build Flutter APK with live URL
```bash
cd frontend
flutter build apk --release \
  --dart-define=API_BASE_URL=https://YOUR_DO_APP_URL/api/v1
```

Install on your Android device:
```bash
flutter install
```

---

## 🛠️ Local Development

### Backend
```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
Copy-Item .env.example .env   # then fill in secrets
alembic upgrade head
uvicorn app.main:app --reload
```

API docs: `http://127.0.0.1:8000/docs`

### Backend with Docker + PostgreSQL
```bash
# Copy env and set GEMINI_API_KEY
cp backend/.env.example backend/.env

docker-compose up --build
```

API available at `http://localhost:8000`

### Flutter Frontend
```powershell
cd frontend
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```

> **Note:** Use `10.0.2.2` for Android Emulator (maps to host localhost). Use your machine's local IP for a real device.

---

## 📁 Project Structure

```
cuddlebook-app/
├── backend/              # FastAPI backend
│   ├── app/
│   │   ├── api/v1/       # Route handlers
│   │   ├── core/         # Config, security, exceptions
│   │   ├── models/       # SQLAlchemy ORM models
│   │   ├── repositories/ # DB access layer
│   │   ├── schemas/      # Pydantic schemas
│   │   └── services/     # Business logic (AI, Auth, PDF)
│   ├── alembic/          # Database migrations
│   ├── Dockerfile
│   └── start.sh          # Migration + server startup
├── frontend/             # Flutter mobile app
│   └── lib/src/
│       ├── core/         # API client, auth, theme, router
│       ├── features/     # Screen-by-screen features
│       └── shared/       # Shared widgets
├── .do/
│   └── app.yaml          # DigitalOcean App Platform spec
└── docker-compose.yml    # Local full-stack dev
```

---

## 🔑 Environment Variables

| Variable | Required | Description |
|---|---|---|
| `DATABASE_URL` | ✅ | PostgreSQL connection string |
| `JWT_SECRET_KEY` | ✅ | Min 32 chars random secret |
| `GEMINI_API_KEY` | ⚡ | Google Gemini for AI features |
| `OPENAI_API_KEY` | ⚡ | OpenAI fallback (optional) |
| `GOOGLE_CLIENT_ID` | Optional | For Google Sign-In |
| `SMTP_HOST` | Optional | For password reset emails |

---

## API Endpoints

| Prefix | Description |
|---|---|
| `/api/v1/auth` | Register, Login, Refresh, Google OAuth |
| `/api/v1/books` | CRUD for user books |
| `/api/v1/books/{id}/chapters` | Chapter management |
| `/api/v1/ai` | Grammar fix, Story mode, Title suggestions |
| `/api/v1/pdf` | PDF export (async jobs) |
| `/api/v1/moods` | Daily mood tracking |
| `/api/v1/tasks` | Task management |
| `/api/v1/profile` | User profile |
| `/health` | Health check |
