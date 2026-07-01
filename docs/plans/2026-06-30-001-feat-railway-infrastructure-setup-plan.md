---
title: "feat: Railway infrastructure and local dev compose for BullQ"
date: 2026-06-30
type: feat
depth: standard
project: BullQ
railway_project_id: 67cff34f-82b8-4b1b-bd2d-658a97a013f7
---

# feat: Railway infrastructure and local dev compose for BullQ

## Summary

Provision managed PostgreSQL and Redis on Railway, wire environment variables across `chat-bullq-api`, `chat-bullq-web`, and `chat-bullq-mcp`, and add a root `docker-compose.yml` so local development matches production dependencies. Use `*.up.railway.app` domains for the first release; custom domains are out of scope.

## Problem Frame

The BullQ project on Railway deploys three application services but no backing data stores. `chat-bullq-api` is **CRASHED** because `DATABASE_URL` is missing (Prisma fails at `migrate deploy`). `chat-bullq-web` runs but likely calls `http://localhost:3001` because `NEXT_PUBLIC_API_URL` was not set at Docker build time. `chat-bullq-mcp` runs but defaults `CHAT_BULLQ_BASE_URL` to `https://api.chat.bravy.com.br`, not the Railway API URL.

The repository has no `docker-compose.yml`; `.env.example` assumes Postgres and Redis on `localhost` without documenting how to start them.

## Requirements

- R1. `chat-bullq-api` reaches **SUCCESS** on Railway and responds on `/docs`.
- R2. PostgreSQL is provisioned as a **Railway managed** service and connected to the API via `DATABASE_URL`.
- R3. Redis is provisioned as a **Railway managed** service and connected to the API via `REDIS_HOST`, `REDIS_PORT`, and `REDIS_PASSWORD` (when applicable).
- R4. API has production JWT secrets, `CORS_ORIGIN`, and `APP_URL` aligned with Railway web/API domains.
- R5. `chat-bullq-web` is rebuilt with `NEXT_PUBLIC_API_URL` pointing at the Railway API (`/api/v1` suffix).
- R6. `chat-bullq-mcp` has `CHAT_BULLQ_BASE_URL` pointing at the Railway API base (no `/api/v1` suffix).
- R7. Database schema is applied (`prisma migrate deploy`) and an admin user exists (seed).
- R8. A root `docker-compose.yml` starts Postgres and Redis for local dev, consistent with `chat-bullq-api/.env.example`.
- R9. Domains remain `*.up.railway.app` for this phase (no custom DNS).

## Key Technical Decisions

- KTD1. **Managed Postgres + Redis on Railway** — Railway plugins provide backups, private networking, and reference variables; self-hosted DB containers on Railway are rejected for operational risk.
- KTD2. **Reference variables over hardcoded connection strings** — Use `${{ServiceName.VAR}}` so credentials rotate without manual copy-paste.
- KTD3. **Railway.app URLs for phase 1** — Faster to ship; custom `*.bravy.com.br` domains deferred to a follow-up.
- KTD4. **`NEXT_PUBLIC_API_URL` as Docker build arg on Railway** — Next.js bakes public env at build time; runtime-only variables are insufficient for the web service.
- KTD5. **Root-level `docker-compose.yml`** — Workspace contains three sibling repos (`chat-bullq-api`, `chat-bullq-web`, `chat-bullq-mcp`); compose at workspace root documents shared infra without coupling deploy artifacts.
- KTD6. **Uploads stay on local filesystem** — No MinIO/S3 in this plan; ephemeral uploads on Railway are accepted until a volume or object store is added later.
- KTD7. **Optional integrations deferred** — `ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, Kirvano/recovery, Google/Members/Hoppe env vars are not required for core login + inbox; configure when those features are needed.

## High-Level Technical Design

```mermaid
flowchart TB
  subgraph railway [Railway production]
    WEB[chat-bullq-web]
    API[chat-bullq-api]
    MCP[chat-bullq-mcp]
    PG[(PostgreSQL managed)]
    RD[(Redis managed)]
  end

  WEB -->|HTTPS NEXT_PUBLIC_API_URL| API
  MCP -->|HTTPS CHAT_BULLQ_BASE_URL| API
  API --> PG
  API --> RD

  subgraph local [Local dev]
    DC[docker-compose.yml]
    PG_L[(postgres:16)]
    RD_L[(redis:7)]
    API_L[chat-bullq-api yarn start:dev]
    DC --> PG_L
    DC --> RD_L
    API_L --> PG_L
    API_L --> RD_L
  end
```

**Startup sequence (API container):** `prisma migrate deploy` → `node dist/src/main`. Failure at migrate blocks the app — correct for production.

**Variable layering:**

| Layer | Service | Critical vars |
|-------|---------|---------------|
| Infra refs | `chat-bullq-api` | `DATABASE_URL`, `REDIS_*` |
| App secrets | `chat-bullq-api` | `JWT_SECRET`, `JWT_REFRESH_SECRET` |
| Public URLs | `chat-bullq-api` | `APP_URL`, `CORS_ORIGIN` |
| Build-time | `chat-bullq-web` | `NEXT_PUBLIC_API_URL` |
| MCP routing | `chat-bullq-mcp` | `CHAT_BULLQ_BASE_URL` |

## Scope Boundaries

**In scope:** Railway managed DB/Redis, env configuration, redeploys, migrate + seed, root docker-compose for local dev, minor `.env.example` alignment.

**Out of scope:** Custom domains, MinIO/S3, Railway volumes for uploads, full integration keys (AI, Kirvano, Google), staging environment, MCP stdio mode.

### Deferred to Follow-Up Work

- Custom domains (`api.chat.bravy.com.br`, etc.) and TLS/DNS cutover.
- Persistent volume or S3-compatible bucket for `uploads/`.
- Railway environment for staging.
- Documenting optional feature env vars in a deployment runbook.

## System-Wide Impact

- **End users:** Web can authenticate and use inbox once API + DB + Redis are healthy.
- **Developers:** `docker-compose up` provides consistent local Postgres/Redis without manual installs.
- **Operations:** Three Railway app services plus two managed plugins; monitor API health via `/docs` and container logs.

## Risks and Dependencies

| Risk | Mitigation |
|------|------------|
| Wrong Redis host (API defaults to `localhost`) | Set explicit `REDIS_HOST` from Railway Redis service reference |
| Web still points to localhost after env set | Must **redeploy** web after `NEXT_PUBLIC_API_URL`; verify built JS bundle |
| JWT secrets missing → auth errors at runtime | Generate with `openssl rand -hex 32` before first successful API start |
| Seed not run → no login | Run `railway run npx prisma db seed` once after first successful migrate |
| Uploads lost on redeploy | Document limitation; defer volume/bucket |
| Service rename breaks `${{...}}` refs | Use exact Railway service names when creating plugins |

## Implementation Units

### U1. Provision managed PostgreSQL and Redis on Railway

**Goal:** Add backing services to project BullQ (`67cff34f-82b8-4b1b-bd2d-658a97a013f7`).

**Requirements:** R2, R3

**Dependencies:** None

**Files:** None (Railway dashboard or CLI only)

**Approach:**

1. In Railway project **BullQ** → **production**, add **PostgreSQL** plugin (suggest service name `Postgres`).
2. Add **Redis** plugin (suggest service name `Redis`).
3. Confirm both services show healthy in the environment graph.

**Test scenarios:**

- Covers R2. Postgres service exists in production environment with a generated `DATABASE_URL`.
- Covers R3. Redis service exists with `REDIS_HOST`, `REDIS_PORT`, and password variables exposed.

**Verification:** Railway environment shows 5 services (3 apps + Postgres + Redis); Postgres and Redis deployments are healthy.

---

### U2. Configure `chat-bullq-api` environment variables

**Goal:** Supply all variables required for API boot, auth, CORS, and Redis/BullMQ.

**Requirements:** R2, R3, R4

**Dependencies:** U1

**Files:** None on Railway (optional later: `chat-bullq-api/.env.example` comment block in U5)

**Approach:**

Set on service `chat-bullq-api` (adjust `${{ServiceName}}` if Railway auto-names differ):

| Variable | Value |
|----------|-------|
| `DATABASE_URL` | `${{Postgres.DATABASE_URL}}` |
| `REDIS_HOST` | `${{Redis.REDISHOST}}` or `${{Redis.REDIS_HOST}}` — verify exact key in Redis service variables |
| `REDIS_PORT` | `${{Redis.REDISPORT}}` or `${{Redis.REDIS_PORT}}` |
| `REDIS_PASSWORD` | `${{Redis.REDISPASSWORD}}` or `${{Redis.REDIS_PASSWORD}}` |
| `JWT_SECRET` | `<openssl rand -hex 32>` |
| `JWT_REFRESH_SECRET` | `<different openssl rand -hex 32>` |
| `JWT_EXPIRATION` | `15m` |
| `JWT_REFRESH_EXPIRATION` | `7d` |
| `NODE_ENV` | `production` |
| `PORT` | `3001` |
| `CORS_ORIGIN` | `https://chat-bullq-web-production-e4f5.up.railway.app` |
| `APP_URL` | `https://chat-bullq-api-production-6e93.up.railway.app` |

**Patterns to follow:** `chat-bullq-api/.env.example`, `chat-bullq-api/src/config/redis.config.ts`, `chat-bullq-api/src/main.ts` (CORS, PORT).

**Test scenarios:**

- Covers R2. After redeploy, API logs show successful Prisma migrate (no `P1012 DATABASE_URL`).
- Covers R3. API starts without Redis connection errors in logs; BullMQ workers initialize.
- Covers R4. `GET /docs` returns 200; CORS header allows web origin.

**Verification:** `curl -sf https://chat-bullq-api-production-6e93.up.railway.app/docs` returns HTML; Railway status **SUCCESS**.

---

### U3. Redeploy API and run database seed

**Goal:** Apply schema and create initial admin user.

**Requirements:** R1, R7

**Dependencies:** U2

**Files:** `chat-bullq-api/prisma/seed.ts` (existing; no code change expected)

**Approach:**

1. Redeploy `chat-bullq-api` (migrate runs automatically via Dockerfile CMD).
2. If seed is not part of deploy, run once: `railway run --service chat-bullq-api npx prisma db seed`.
3. Confirm admin from seed: `admin@bravy.com` / `Admin@123` (rotate password after first login in production).

**Test scenarios:**

- Covers R7. Seed is idempotent — second run logs "admin já existe" without error.
- Login via API or web with seed credentials succeeds.

**Verification:** Prisma migrations table populated; admin user row exists in `User` table.

---

### U4. Configure and rebuild `chat-bullq-web`

**Goal:** Frontend calls Railway API, not localhost.

**Requirements:** R5, R1

**Dependencies:** U2 (API must be up for end-to-end test)

**Files:** `chat-bullq-web/Dockerfile` (existing build-arg contract)

**Approach:**

1. Set Railway variable on `chat-bullq-web`:
   - `NEXT_PUBLIC_API_URL` = `https://chat-bullq-api-production-6e93.up.railway.app/api/v1`
2. Ensure Railway Docker build passes the arg (Railway usually maps env to build; if not, set **Docker build argument** `NEXT_PUBLIC_API_URL` in service settings).
3. **Redeploy** web (rebuild required).

**Patterns to follow:** `chat-bullq-web/src/lib/api.ts`, `chat-bullq-web/src/lib/socket.ts`.

**Test scenarios:**

- Covers R5. Built bundle contains Railway API host, not `localhost:3001`.
- Login page loads; auth request goes to Railway API (check browser network tab).
- WebSocket connects to API origin for realtime.

**Verification:** User can log in at `https://chat-bullq-web-production-e4f5.up.railway.app` with seed admin.

---

### U5. Configure `chat-bullq-mcp`

**Goal:** MCP validates API keys against the live Railway API.

**Requirements:** R6

**Dependencies:** U2, U3 (need at least one valid API key for full MCP auth test — optional)

**Files:** `chat-bullq-mcp/src/config.ts`

**Approach:**

Set on `chat-bullq-mcp`:

| Variable | Value |
|----------|-------|
| `CHAT_BULLQ_BASE_URL` | `https://chat-bullq-api-production-6e93.up.railway.app` |

Do **not** set `CHAT_BULLQ_API_KEY` in HTTP mode (per-user Bearer tokens).

Redeploy if needed (runtime env only — no rebuild required).

**Test scenarios:**

- `GET https://chat-bullq-mcp-production.up.railway.app/health` returns `status: ok`.
- `POST /mcp` without Bearer returns 401; with invalid key returns 403.

**Verification:** Health endpoint OK; base URL in logs/config points to Railway API.

---

### U6. Add root `docker-compose.yml` for local development

**Goal:** One command starts Postgres and Redis matching `.env.example`.

**Requirements:** R8

**Dependencies:** None (can parallelize with U1–U5)

**Files:**

- `docker-compose.yml` (create at workspace root)
- `chat-bullq-api/.env.example` (update comments/ports if needed)

**Approach:**

Create `docker-compose.yml` with:

- **postgres:16** — database `chat_bullq`, user/password aligned with `.env.example` (`bravy` / `bravy123`), port `5432:5432`, named volume for data persistence.
- **redis:7** — port `6379:6379`, no auth for local simplicity (or optional password documented in `.env.example`).

Add brief comment header in compose file: apps run on host via `yarn start:dev` in each subfolder; compose only provides infra.

Optional: add `.env.example` note that `docker compose up -d` must run before `chat-bullq-api`.

**Patterns to follow:** `chat-bullq-api/.github/workflows/evals.yml` (postgres:16, redis:7 images).

**Test scenarios:**

- `docker compose up -d` → Postgres accepts connection on `localhost:5432`.
- Redis responds to `PING` on `localhost:6379`.
- `chat-bullq-api` with copied `.env` from `.env.example` starts locally after `prisma migrate dev`.

**Verification:** Local API boots against compose services without manual Postgres/Redis install.

---

### U7. End-to-end production smoke test

**Goal:** Confirm the full stack works on Railway.

**Requirements:** R1, R5, R6, R9

**Dependencies:** U1–U6 (compose not required for Railway smoke test)

**Files:** None

**Approach:**

Checklist:

1. API `/docs` — 200
2. Web `/inbox` — loads after login
3. MCP `/health` — 200
4. Create/list conversation (basic API or UI)
5. Confirm no 502 on API domain

**Test scenarios:**

- Happy path: admin login → inbox loads → API health stable for 5 minutes.
- Error path: API without `DATABASE_URL` (pre-fix state) — document as regression to avoid.

**Verification:** All three services **SUCCESS** in Railway; smoke checklist passed.

## Open Questions

- Exact Railway reference variable names for Redis (`REDISHOST` vs `REDIS_HOST`) — resolve at U2 by listing variables on the Redis plugin service.
- Whether Railway web build automatically passes `NEXT_PUBLIC_*` as Docker build args — verify in service build settings during U4.

## Sources and Research

- Prior conversation audit: API crash logs (`P1012 DATABASE_URL`), Railway variable listing (only `RAILWAY_*` set), service status (API CRASHED, web/MCP SUCCESS).
- `chat-bullq-api/Dockerfile` — migrate-on-start behavior.
- `chat-bullq-web/Dockerfile` — `ARG NEXT_PUBLIC_API_URL`.
- `chat-bullq-mcp/src/config.ts` — default base URL.
- User scope decisions: managed infra, railway.app domains, include local compose.
