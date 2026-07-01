# BullQ

Meta repositório do produto **BullQ** (omnichannel + CRM). Contém infraestrutura de desenvolvimento local, documentação compartilhada e planos de engenharia.

Os aplicativos vivem em repositórios separados e são deployados individualmente na Railway.

## Repositórios

| Repo | Stack | Railway |
|------|-------|---------|
| [chat-bullq-api](https://github.com/marco-quintella/chat-bullq-api) | NestJS, Prisma, PostgreSQL, Redis | `chat-bullq-api` |
| [chat-bullq-web](https://github.com/marco-quintella/chat-bullq-web) | Next.js | `chat-bullq-web` |
| [chat-bullq-mcp](https://github.com/marco-quintella/chat-bullq-mcp) | MCP HTTP server | `chat-bullq-mcp` |

## Layout local

Clone este repositório e os três apps no **mesmo diretório pai**:

```text
bullq/                  # este repo (compose, docs)
chat-bullq-api/
chat-bullq-web/
chat-bullq-mcp/
```

```bash
mkdir bullq-workspace && cd bullq-workspace

git clone https://github.com/marco-quintella/bullq.git .
git clone https://github.com/marco-quintella/chat-bullq-api.git
git clone https://github.com/marco-quintella/chat-bullq-web.git
git clone https://github.com/marco-quintella/chat-bullq-mcp.git
```

## Desenvolvimento local

### 1. Infraestrutura (Postgres + Redis)

```bash
docker compose up -d
```

### 2. API

```bash
cd chat-bullq-api
cp .env.example .env
yarn install
yarn prisma migrate dev
yarn prisma:seed   # admin@bravy.com / Admin@123 (dev)
yarn start:dev
```

API: http://localhost:3001 — Swagger: http://localhost:3001/docs

### 3. Web

```bash
cd chat-bullq-web
cp .env.example .env   # se existir; senão NEXT_PUBLIC_API_URL=http://localhost:3001/api/v1
yarn install
yarn dev
```

Web: http://localhost:3000

### 4. MCP (opcional, modo HTTP local)

```bash
cd chat-bullq-mcp
npm install
CHAT_BULLQ_BASE_URL=http://localhost:3001 node dist/index.js
```

## Produção (Railway)

Projeto: **BullQ** — ambiente `production`.

| Serviço | URL |
|---------|-----|
| Web | https://chat-bullq-web-production-e4f5.up.railway.app |
| API | https://chat-bullq-api-production-6e93.up.railway.app |
| MCP | https://chat-bullq-mcp-production.up.railway.app |

Infraestrutura gerenciada na Railway: **Postgres** + **Redis** (serviços separados dos apps).

## Documentação

- `docs/plans/` — planos de implementação e infraestrutura

## Branches e releases

- `main` em cada repo = produção (deploy automático na Railway)
- Features: `feat/<nome>` — fixes: `fix/<nome>`
- Releases: versionar por repo (`api-v1.2.0`, `web-v1.2.0`) ou registrar no changelog deste meta repo
