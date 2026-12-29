# Deployment Guide

TrainerApp deploys as two separate services:
- **Backend + Database** → Railway
- **Frontend** → Vercel

Both auto-deploy from GitHub on every push to `main`.

---

## Prerequisites

- GitHub repo with the monorepo pushed
- [Railway account](https://railway.app) (free tier gives $5/month credit)
- [Vercel account](https://vercel.com) (free tier is sufficient)
- [Cloudinary account](https://cloudinary.com) (free tier — exercise media uploads)

---

## Step 1 — Railway (Backend + Database)

### 1a. Create the project

1. Go to [railway.app](https://railway.app) → **New Project**
2. Select **Deploy from GitHub repo** → authorise Railway → select your repo
3. Railway will detect the monorepo. When prompted for the root directory, leave it as `/` — the `railway.json` at the repo root handles the build command.

### 1b. Add PostgreSQL

1. In your Railway project → **New** → **Database** → **Add PostgreSQL**
2. Railway automatically injects `DATABASE_URL` into all services in the same project — you don't need to set it manually.

### 1c. Set environment variables

In the Railway backend service → **Variables** tab, add:

```
NODE_ENV              = production
PORT                  = 3001
CORS_ORIGIN           = https://your-app.vercel.app   ← update after Vercel step
VERCEL_PROJECT_SLUG   = your-vercel-project-name      ← e.g. just-train-frontend
JWT_SECRET            = <generate below>
JWT_ACCESS_TTL        = 15m
JWT_REFRESH_TTL_MS    = 604800000
COOKIE_SECRET         = <generate below>
CLOUDINARY_CLOUD_NAME = <from Cloudinary dashboard>
CLOUDINARY_API_KEY    = <from Cloudinary dashboard>
CLOUDINARY_API_SECRET = <from Cloudinary dashboard>
```

`CORS_ORIGIN` is the exact Vercel production URL (no trailing slash).
`VERCEL_PROJECT_SLUG` is the project name portion of your Vercel URL — e.g. if your URL is
`https://just-train-frontend.vercel.app`, the slug is `just-train-frontend`. This lets Railway
accept CORS requests from Vercel preview/branch deploy URLs automatically.

**Generate secrets:**
```bash
# JWT_SECRET (64 bytes)
node -e "console.log(require('crypto').randomBytes(64).toString('hex'))"

# COOKIE_SECRET (32 bytes)
node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"
```

Monitoring (Phase 18 — optional, but Go Live requires Sentry to be receiving events):
```
SENTRY_DSN            = https://...@o....ingest.sentry.io/...   ← Sentry *Node* project DSN
TELEMETRY_SINK        = postgres                                ← default; `none` to discard product events
```
`RAILWAY_GIT_COMMIT_SHA` is injected by Railway and becomes the Sentry release.
The frontend's DSN is a separate Sentry *React* project, set in Vercel as
`VITE_SENTRY_DSN` (Production only — a DSN is a public write-only address, not a secret).
Source-map upload needs three more Vercel build-time variables (Production only, **not**
`VITE_`-prefixed, so they never reach the browser): `SENTRY_AUTH_TOKEN` (a real secret),
`SENTRY_ORG`, `SENTRY_PROJECT`. On **both** Sentry projects turn on *Settings → Security &
Privacy → Prevent Storing of IP Addresses* — the SDK's `sendDefaultPii: false` does not stop
Sentry inferring the IP server-side for browser events. Full runbook:
`docs/user-tasks/phase-18-monitoring-setup.md`.

Optional (email — monthly reports, at-risk alerts, and email verification):
```
RESEND_API_KEY        = re_...
REPORT_FROM_EMAIL     = reports@yourdomain.com   ← must be a verified domain in Resend
APP_URL               = https://your-app.vercel.app   ← FRONTEND origin, no trailing slash
UPSTASH_REDIS_URL     = rediss://...
```

⚠️ **All three of `RESEND_API_KEY`, `REPORT_FROM_EMAIL` and `APP_URL` must be set for any
transactional email to go out** — verification, password-reset and change-email links alike.
`services/email.service.ts` refuses to send with any of them missing (there is no fallback
domain: an earlier default of `https://trainerapp.io` would have mailed live tokens to a
domain this project does not own). `APP_URL` is the **frontend** origin (the custom domain
once live; the Vercel URL until then), not the Railway backend URL — it builds
`${APP_URL}/verify-email?token=…` and `${APP_URL}/reset-password?token=…`.

What fails without them: registration still succeeds (the verification send is logged and
skipped; the dashboard banner never clears — verification is advisory anyway), and
**forgot-password accepts the request but no mail arrives** (`send_failed` in the logs and a
Sentry event). Password recovery is therefore unavailable until email is configured.

**Two things about Railway variables that cost an hour each on the 2026-09-16 cut-over:**
- **They belong on the backend service, not Postgres.** Every service has its own Variables
  tab; `CORS_ORIGIN`, `APP_URL`, the Cloudinary/Resend/Sentry keys are read by the Node
  process. Putting them on the Postgres service redeploys Postgres and changes nothing.
- **Edits are staged until you click Deploy.** Saving a variable shows a banner on the
  service ("N changes — Deploy"); until it is clicked the running deployment keeps its old
  environment, and *Redeploy* on the deployments list rebuilds the old snapshot. The tell
  in the logs: `hostname` / `deployment` unchanged. Symptom seen: `Origin https://www.just-train.fit
  not allowed by CORS` on every request an hour after the variable was "set".

### 1d. Run the database migration

> ⚠️ **Never run `db:push` against production.** `drizzle-kit push` applies *additive*
> changes (new tables/columns) but **silently skips destructive ones** (dropped/renamed
> columns, dropped tables) to avoid data loss. Relying on it for prod is what caused the
> 2026-07 template/session drift: the code was refactored nested→flat, the ADD columns
> landed on prod but the DROP of `workout_id`/`workouts` (and `template_workout_id`/
> `template_workouts`) never did, so prod ran an old nested schema against flat code and
> `GET /sessions/:id` 500'd. Use generated migrations for prod — they apply drops.

**One procedure for every schema change (since 2026-12-28, task #33).** Generated migrations
are the **only** way schema reaches prod. `docs/sql/` is for one-off **data** fixes (below), not
schema. Before 2026-12-28 schema went in by hand SQL and was never recorded; the chain was squashed
into one generated baseline (`apps/backend/drizzle/0000_baseline.sql`) and prod's record
(`drizzle.__drizzle_migrations`) was brought in step — release note
`docs/release-notes/migration-squash-baseline.md`.

1. **Change the schema, generate, commit both together** (from `apps/backend`):
   ```bash
   pnpm db:generate
   ```
   Read the generated `drizzle/NNNN_*.sql` before committing. A rename prompts interactively —
   answer it locally. **CI enforces this step:** it runs `drizzle-kit generate`, fails if a new file
   appears (schema changed without a migration), then builds a scratch database from empty with
   `migrate`, compares it with `push`, and re-runs `migrate` to prove it is a no-op
   (`scripts/migration-check.sh`).
2. **Apply to prod before pushing code that uses it** (column *add*: SQL first, then code —
   Drizzle's `findFirst` selects every column, so code that knows a new `trainers` column breaks
   *login* until the column exists; old code ignores an extra column). From `apps/backend`, zsh, one
   line at a time (URL: Railway → Postgres → Variables → `DATABASE_PUBLIC_URL`; never save it):
   ```bash
   read -rs "DATABASE_URL?Prod URL: "; echo
   export DATABASE_URL
   pnpm exec drizzle-kit migrate
   ```
   The migrator runs every journal entry newer than the newest recorded `created_at`, all in one
   transaction (a failure leaves prod unchanged). It reads only that timestamp — it never compares
   hashes — so **never hand-insert or delete rows** in `drizzle.__drizzle_migrations`.
   A shell `DATABASE_URL` overrides `apps/backend/.env`; forgetting the export hits the local DB.
3. **Verify prod equals the code** (scratch Postgres 18 in Docker; see the script header):
   ```bash
   ./scripts/schema-drift.sh     # must print: NO DRIFT
   ```
4. Push the code.

Column *drops* run the other way (code that no longer reads the column ships first, the migration
in a later deploy) — avoid when possible.

`db:push` is for the **local** dev DB only (fast iteration, no migration files). It must
never touch production. If prod and code ever diverge, `scripts/schema-drift.sh` shows exactly
where; the code in `db/schema/*` is the authority — fix it with a generated migration.

**One-off data migrations (dedup, backfill, repoint, delete) default to `ROLLBACK`.**
Any hand-written SQL that mutates production *data* (not schema) must be authored so the
**safe path is the no-edit path**: wrap the whole thing in a single `BEGIN … ROLLBACK`
transaction, and include report `SELECT`s — before/after counts, a preview of any
name→id mapping, and a "what remains" check. Running the file as-is is then a **dry run**
that prints exactly what *would* change and discards it. Applying is a deliberate edit:
change the final `ROLLBACK;` → `COMMIT;` only after the report looks right.

Two reasons this matters: (1) a single transaction auto-rolls-back on any SQL *error*, but
a result that is *logically wrong yet valid* (wrong rows deleted, mis-repointed FK) commits
silently — the dry run is the only gate that catches it; (2) resolve targets by name/key,
never hardcoded UUIDs, and structure JOINs so an unmatched row is simply skipped, so a
typo'd mapping fails safe (row left untouched) instead of being orphaned or deleted.
See `docs/sql/migrate-exercises-to-public-library.sql` and
`docs/sql/merge-casual-draft-exercises.sql` for the pattern.

### 1e. Note your Railway URL

From the Railway service → **Settings** → **Domains** → copy the generated URL.
It will look like: `https://trainerapp-production.up.railway.app`

---

## Step 2 — Vercel (Frontend)

> **Where the project lives (2026-09-14):** `https://vercel.com/remarkable-embrace/just-train` —
> a *team* scope named `remarkable-embrace` (Vercel auto-migrated Hobby accounts into
> teams with generated names). The owning login is the **email** account (the address that
> is also the GitHub primary), not a GitHub-linked login. If the dashboard looks empty,
> switch scope with the dropdown top-left; if "Continue with GitHub" bounces you to
> "login with your email then link GitHub", do exactly that once (Settings →
> Authentication → Link GitHub). Logging in by email with an address that has no
> account silently creates a new, empty one — an empty dashboard does not mean the
> project is gone.

### 2a. Import the project

1. Go to [vercel.com](https://vercel.com) → **Add New Project** → **Import Git Repository**
2. Select your GitHub repo
3. Vercel will detect `vercel.json` at the root — no manual framework configuration needed

### 2b. Hardcode the Railway URL in vercel.json

Open `apps/frontend/vercel.json` and set the Railway backend hostname directly in the rewrite destination:

```json
{
  "rewrites": [
    {
      "source": "/api/:path*",
      "destination": "https://your-app-production.up.railway.app/api/:path*"
    }
  ]
}
```

Replace `your-app-production.up.railway.app` with the hostname from Step 1e.

**Why hardcoded, not an env var?** Vercel does not substitute user-defined environment
variables inside `vercel.json` rewrite destinations — only Vercel system variables work
there. Using `$RAILWAY_BACKEND_URL` in the destination silently fails with
`DNS_HOSTNAME_NOT_FOUND` at runtime.

The Railway hostname is not sensitive (it's already public) so hardcoding it is correct.

Routing through the proxy means:
- No CORS — browser sees requests as same-origin (both on `your-app.vercel.app`)
- Refresh token cookie works on page reload (same origin, no cross-site restrictions)

**Do NOT set `VITE_API_URL` in Vercel.** Leaving it unset causes the frontend to
default to `/api/v1`, which the Vercel proxy rewrites to your Railway backend.
Setting `VITE_API_URL` to the Railway URL directly bypasses the proxy, breaks
refresh token cookies, and causes CORS errors.

### 2c. Deploy

Click **Deploy**. Vercel will run `pnpm --filter frontend build` and host the output.

### 2d. Note your Vercel URL

It will look like: `https://trainerapp.vercel.app`

---

## Step 3 — Wire them together

### Update CORS on Railway

Go back to Railway → backend service → **Variables** → update `CORS_ORIGIN` to your
exact Vercel production URL (no trailing slash):
```
CORS_ORIGIN = https://your-app.vercel.app
```

The `CORS_ORIGIN` setting is used for local development and as a fallback.
In production, API requests from the frontend travel through the Vercel proxy
(same origin) so CORS is not triggered — but the env var must still be set
correctly for the Railway CORS config to initialise properly.

Redeploy the backend after updating the variable.

---

## Step 4 — Verify

1. Open your Vercel URL in a browser
2. Register a new account — this seeds the exercise library and default templates
3. Check Railway logs to confirm the backend is healthy
4. Open on your phone → tap the share button → **Add to Home Screen** for the PWA install

---

## Custom domain (done 2026-09-16: `just-train.fit`)

- **Vercel**: Project Settings → Domains → add the apex and `www`. Vercel picks one as
  canonical and 308-redirects the other — for this app **`www.just-train.fit` is canonical**.
  DNS records must be **DNS-only** at Cloudflare (grey cloud), not proxied — Vercel issues the
  certificate itself, and a proxied record adds a hop to `X-Forwarded-For` and can inject
  scripts into the page.
- **Railway needs no domain** — the browser only ever talks to Vercel, which proxies `/api/*`.
  But the proxy forwards the browser's `Origin`, so the backend's CORS allow-list must list
  the new hosts: `CORS_ORIGIN=https://just-train.fit,https://www.just-train.fit` and
  `APP_URL=https://www.just-train.fit` (canonical host, so email links don't bounce through
  a redirect). Then click Deploy (see 1c).
- The refresh cookie is `SameSite=Strict` now that the app is first-party on its own domain (G19).

---

## Troubleshooting

**Login works but I get logged out immediately**
→ Check that `CORS_ORIGIN` on Railway matches your exact Vercel URL (no trailing slash)
→ Confirm `NODE_ENV=production` is set — this enables `secure` + `sameSite=none` on the cookie

**Database errors on first deploy**
→ Apply the migrations with `drizzle-kit migrate` (section 1d, step 2) — never `db:push` against prod

**Build fails on Railway**
→ Check that `pnpm-lock.yaml` is committed to the repo
→ Railway uses `--frozen-lockfile` — the lockfile must be up to date

**CORS error in browser console**
→ `VITE_API_URL` is set in Vercel — remove it. The frontend must use the Vercel proxy.
→ `RAILWAY_BACKEND_URL` is not set in Vercel — add it (hostname only, no https://).
→ `CORS_ORIGIN` is missing or wrong on Railway — set it to your exact Vercel URL.
→ After any env var change, redeploy both services.

---

## Local dev after this change

The shared package now needs to be compiled before the backend can start in production mode. For local dev, `tsx` reads TypeScript directly so it still works. But if you ever run `node dist/index.js` locally:

```bash
pnpm --filter @trainer-app/shared build
pnpm --filter backend build
pnpm --filter backend start
```

The `pnpm dev` command (uses `tsx`) is unaffected.
