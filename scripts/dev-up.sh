#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

echo "Starting Postgres + Redis..."
docker compose up -d

echo ""
echo "Infra ready. Next steps:"
echo "  cd chat-bullq-api && cp .env.example .env && yarn prisma migrate dev && yarn start:dev"
echo "  cd chat-bullq-web && yarn dev"
