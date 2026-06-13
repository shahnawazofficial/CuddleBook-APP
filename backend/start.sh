#!/bin/sh
set -e

# DigitalOcean managed DB provides DATABASE_URL as "postgresql://..."
# SQLAlchemy + psycopg (v3) requires "postgresql+psycopg://..."
# Rewrite the scheme if needed.
if echo "$DATABASE_URL" | grep -q "^postgresql://"; then
    export DATABASE_URL=$(echo "$DATABASE_URL" | sed 's|^postgresql://|postgresql+psycopg://|')
    echo "==> Rewrote DATABASE_URL scheme to postgresql+psycopg"
fi

echo "==> Running database migrations..."
alembic upgrade head

echo "==> Starting CuddleBook API..."
exec uvicorn app.main:app \
  --host 0.0.0.0 \
  --port 8000 \
  --workers 2 \
  --log-level info
