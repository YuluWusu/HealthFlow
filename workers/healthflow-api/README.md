# HealthFlow API Proxy (`healthflow-api`)

Cloudflare Worker proxy protecting `GEMINI_API_KEY` and `USDA_API_KEY` so the Flutter app never ships provider API keys inside distributed binaries.

> **Step-by-step replication guide (Vietnamese, using Cloudflare CLI `cf`):** See [docs/cloudflare-worker-setup-guide.md](../../docs/cloudflare-worker-setup-guide.md).

## Endpoints

| Method | Path | Auth | Purpose |
|---|---|---|---|
| `GET` | `/health` | Public | Liveness check (`{ "status": "ok" }`) |
| `POST` | `/api/v1/gemini/generate` | Firebase ID Token (`Bearer`) | Validates RS256 signature (Google JWKS), `iss`, `aud`, `exp`, `iat`, `sub`, enforces 64 KiB payload cap, runs server-side Gemini model fallback, returns normalized `{ text, model, finishReason }` |
| `GET` | `/api/v1/usda/foods/search?query=...&pageSize=25` | Public (validated + cached + burst-limited) | Validates query length (`2..120`), bounds `pageSize` (`1..60`), caches responses for 6h via Workers Cache API, strips unused fields, attaches `USDA_API_KEY` upstream only |

## Security Notes & Rate-Limiting Limits

- **Never treat CORS as authentication.** `ALLOWED_ORIGINS` only controls browser cross-origin access; mobile clients bypass CORS.
- **No generic proxy:** Unknown routes return `404`; unexpected fields (`endpoint`, `url`, `apiKey`, etc.) or query params return `400`.
- **No PII or secret logging:** Logs contain only structured event names, model IDs, HTTP status codes, and error class names — never API keys, `Authorization` headers, or user health payloads.
- **Rate limiting limitation:** `IsolateRateLimiter` operates in-memory per Worker isolate and is **not globally consistent** across Cloudflare PoPs. For production global enforcement, configure **Cloudflare WAF Rate Limiting Rules** (or a Durable Object / Workers Rate Limiting binding), which may require a paid Cloudflare plan depending on account quota/rule counts.
- **Required secrets (Cloudflare only):**
  - `GEMINI_API_KEY`
  - `USDA_API_KEY`
- **Non-secret config:**
  - `FIREBASE_PROJECT_ID` — must match the Firebase project issuing client ID tokens (`aud` and `iss` checks).
  - `ALLOWED_ORIGINS` — optional comma-separated list of allowed browser origins (never `*`).

## Run & Deploy via Docker / Podman Container (zero host Node install)

**Guided 1-click setup & deploy (Windows CMD / PowerShell):** run [`deploy-worker.bat`](./deploy-worker.bat) (uses Docker if running, automatically falls back to Podman; supports browser OAuth link or `CLOUDFLARE_API_TOKEN`).

```powershell
# 1. Build container image (node:22-slim + ca-certificates + cf)
docker build -t healthflow-api:latest workers/healthflow-api

# 2. Typecheck + unit tests (no Cloudflare account required)
docker run --rm healthflow-api:latest

# 3. Local dev server (mount uncommitted .dev.vars)
docker run --rm -it -p 8787:8787 `
  -v "${PWD}/workers/healthflow-api/.dev.vars:/app/.dev.vars:ro" `
  healthflow-api:latest cf dev --ip 0.0.0.0

# 4. Dry-run deploy
docker run --rm healthflow-api:latest cf deploy --dry-run

# 5. Deploy & provision secrets (or use deploy-worker.bat for guided OAuth/secrets)
docker run --rm -it `
  -e CLOUDFLARE_API_TOKEN="$env:CLOUDFLARE_API_TOKEN" `
  -e CLOUDFLARE_ACCOUNT_ID="$env:CLOUDFLARE_ACCOUNT_ID" `
  healthflow-api:latest cf deploy
```

> **Note on `cf` CLI beta behavior:** Verify exact `cloudflare.config.ts` compatibility with the installed `cf` version during `cf deploy --dry-run`. Some beta releases of `cf workers secrets update` overwrite previously stored secrets when updating a single key — prefer bulk secret updates (`cf workers secrets bulk`) or re-verify both `GEMINI_API_KEY` and `USDA_API_KEY` exist after deploying.

## Official Cloudflare CLI (`cf`) Commands

```bash
npm install --global cf@latest

cf init workers/healthflow-api --package-manager npm

cd workers/healthflow-api

cf dev

npm run check

cf deploy --dry-run

cf auth login

cf deploy

cf workers secrets update GEMINI_API_KEY --worker healthflow-api

cf workers secrets update USDA_API_KEY --worker healthflow-api
```

> Do not commit `.dev.vars` or real credentials. Deployment and secret provisioning require the Cloudflare account owner's authorization.

## Flutter Client Configuration

After deploying, pass only the **public** Worker base URL when running/building Flutter:

```bash
flutter run --dart-define=HEALTHFLOW_API_BASE_URL=https://healthflow-api.<your-subdomain>.workers.dev
```
