@/workbench/CLAUDE.md

# TrainerApp — Claude Code Project Memory

> Claude reads this file at the start of every session.
> Keep it factual and concise — conventions, not tutorials.

## What this is

TrainerApp is a mobile-first PWA for fitness trainers and athletes. Progress narrative engine — logging is the input, the output is "Is this client moving forward?" Two user types (trainer mode, athlete mode), one shared infrastructure.

**Current version:** v2.14.0

## Key docs — read before making changes

@./docs/PROJECT_STATE.md
@./docs/STYLE_GUIDE.md
@./docs/CONTRIBUTING.md

## Reference docs — read on demand (NOT auto-loaded; grep/read when the task touches them)

These are plain pointers, not `@` imports, so they do not consume context every session.
Open them when the task actually needs them.

- `docs/CHANGELOG.md` — per-change history + rationale + ⚠️ caveats. `grep` it for a feature
  area before touching that area, so you don't undo a deliberate decision. Entries for v2.13.0
  and earlier live in `docs/CHANGELOG-ARCHIVE.md`.
- `docs/DEFERRED_ITEMS.md` — what's intentionally deferred and when to revisit.
- `docs/DEPLOYMENT.md` — Railway/Vercel deploy procedure.
- `docs/DATA_FLOW.md` — end-to-end data flow per operation.

## Before deploy changes — read on demand

- `docs/RAILWAY_ERRORS.md`

## Tech stack

- Frontend: React 18, Vite, TypeScript, Tailwind CSS
- State: TanStack Query (server), Zustand (client)
- Backend: Fastify 5, TypeScript, Drizzle ORM, PostgreSQL
- Shared: Zod schemas in `packages/shared/` — compiled to CJS via `tsc -p tsconfig.build.json`
- Auth: JWT access tokens (15min, in-memory) + argon2id + httpOnly refresh cookies (7 day)
- Media: Cloudinary
- Email: Resend
- Queue: BullMQ + Upstash Redis
- Hosting: Railway (backend + Postgres) + Vercel (frontend)

## Critical build rules

1. `packages/shared` compiles to CJS via `pnpm build`. The `main` field points to `dist/index.js`. Never revert to ESM-only — Railway breaks.
2. Vercel root directory is `apps/frontend` — `vercel.json` must exist there.
3. After any shared package change: `cd packages/shared && pnpm build` then verify both apps typecheck.
4. After a fresh `pnpm install`, run `pnpm --filter @trainer-app/shared build` before starting dev — the `prepare` hook was removed to fix Railway builds (Railway's auto-install runs with NODE_ENV=production, skipping devDeps and breaking `tsc`). The `railway.json` buildCommand handles this explicitly in CI.
5. **After any schema change, run `pnpm db:generate` (in `apps/backend/`) and commit the migration with the schema change.** Skipping this creates a drift between the Drizzle snapshot and the production DB — the `templates.type` column incident caused all templates to fail loading on every device. CI now fails a schema change that has no migration. Generated migrations applied with `drizzle-kit migrate` are the only schema path to prod; `docs/sql/` is for data fixes only (procedure: `docs/DEPLOYMENT.md` 1d).

## Terminology — use these exactly, never synonyms

- **Session** = single training event
- **Workout** = typed block within a session (resistance, cardio, etc.)
- **Exercise** = named movement in the library
- **Set** = one recorded effort (atomic tracking unit)
- **Circuit** = a group of exercises performed round-major (interwoven) — one set of each per round; members share a `circuit_id`, rounds = shared target sets
- **Template** = reusable session plan
- **Trainer** = app's primary user (never "user" or "coach")
- **Client** = person whose training a Trainer manages
- **Self-client** = Client record representing the Trainer themselves (isSelf=true)
- **Snapshot** = point-in-time measurement capture
- **Challenge** = measurable goal with a deadline

## Code conventions

- Functional over imperative. No classes. Prefer pure functions.
- No `!` non-null assertions — use `??` fallback or guard.
- No `as any` — use proper types or `as unknown as T`.
- Unused variables prefixed with `_`.
- Components never call `apiClient` directly — use query hooks from `lib/queries/`.
- All top-level query hooks must have `enabled: !!accessToken`.
- All animation values in `lib/interactions.ts`.
- Backend logging: always `routeLog(app)`, never `app.log` directly.
- Drizzle: always guard `.returning()` results, never use `!`.

## Working process

**Think before coding.** State assumptions out loud before starting. If the request is ambiguous, ask. If a simpler approach exists, push back. Stop when confused — name what is unclear, do not pick one interpretation and run.

**Simplicity first.** Write the minimum code that solves the problem. No speculative abstractions. No flexibility nobody asked for. The test: would a senior engineer call this overcomplicated?

**Surgical changes.** Touch only what the task requires. Do not improve neighboring code. Do not refactor what is not broken. Every changed line should trace back to the request.

**Goal-driven execution.** Turn vague instructions into verifiable targets before writing a line. "Add validation" becomes "write tests for invalid inputs, then make them pass."

**Deliberate shortcuts get a `ponytail:` comment.** When you consciously take a simpler path that has a known ceiling, mark it so it doesn't become invisible debt:
```typescript
// ponytail: linear scan fine at this scale. ceiling: >500 clients. upgrade: add index when real.
```
These are intentional choices, not bugs. They surface at phase boundaries via `/phase-audit`.

## Fix quality — always fix the root cause, not the symptom

When something is broken — a failing test, a type error, a runtime bug — find out *why* before touching code.

**Never:**
- Change an assertion to match wrong behavior
- Widen a type (`as any`, union with `unknown`) to silence a complaint
- Add a `try/catch` or `?? null` to hide a crash without understanding its source
- Use a longer timeout to fix a slow operation
- Write test-only code paths (`if (process.env.NODE_ENV === 'test')`)
- Mock a return value in a test that papers over a broken assumption in production code

**Always:**
- Understand why the error occurs before writing a fix
- Fix the code, the setup, or the test infrastructure — whichever is actually wrong
- Prefer using the correct API over adapting to the wrong one (e.g. synchronous `controller` vs async `getRegistration()` when the synchronous check is semantically right)
- Run tests in an environment that matches production as closely as possible (e.g. `vite preview` not `vite dev` for SW tests that depend on the precache manifest)

If you're not sure why something is failing, say so rather than speculating with a patch.

## Key design decisions

- **`role` vs `trainerMode`**: `role` is auth/permissions (`trainer` | `admin`). `trainerMode` is product UX (`trainer` | `athlete`). Every trainer row has `role = 'trainer'`; their *mode* determines whether they see the client roster or just their own training. These are different fields for different purposes.
- **Email verification tokens use SHA-256, not argon2.** Verification tokens are single-use, 24h TTL, and 48 bytes of entropy. SHA-256 is deterministic — we can query the DB by hash directly. argon2 has random salts and is designed for passwords that get guessed repeatedly; it's wrong here and slow. Never change this without understanding the threat model.
- **Never commit credentials to this repo**, even though it is private.

## Adding a column — 4-file checklist (same commit)

1. Schema file (`apps/backend/src/db/schema/`)
2. Serializer function in the route file
3. Response schema in `packages/shared/src/schemas/response-schemas.ts`
4. Test factory in `apps/backend/src/__tests__/helpers/factories.ts`

Also update storybook fixtures if they construct the affected response type inline.

## Adding a preference field

All six files: schema → serializer → response schema → `usePreferences.ts` → `PreferencesPage.tsx` → test factory.

## Git workflow

```bash
# Hotfix (no tag)
./hotfix.sh "fix: description"

# Release (commits, tags, pushes)
./release.sh v2.13.0 "feat: description"
```

## Command directories — run from the correct location

Some commands must be run from a specific directory. Always include the directory when giving instructions.

| Command | Directory | Notes |
|---|---|---|
| `pnpm db:push` | `apps/backend/` | Applies schema changes to the **local** DB only — never use against production |
| `pnpm db:generate` | `apps/backend/` | Generate migration file after schema change — commit it with the schema change (CI enforces) |
| `pnpm exec drizzle-kit migrate` | `apps/backend/` | Apply pending migrations to production, before pushing the code — prod URL via hidden `read` into `DATABASE_URL`, never saved to a file (`docs/DEPLOYMENT.md` 1d) |
| `./scripts/schema-drift.sh` | `apps/backend/` | Prove prod's schema equals the code (needs a scratch Postgres 18; see header) — must print NO DRIFT |
| `./scripts/migration-check.sh` | `apps/backend/` | The CI migration gate, run locally |
| `pnpm db:seed` | `apps/backend/` | Seeds exercises and default templates |
| `pnpm verify` | `/workspace` (root) | **The pre-commit gate**: shared build → typecheck → all tests → lint, stopping at the first failure. Run this, not the four separately |
| `pnpm --filter @trainer-app/shared build` | `/workspace` (root) | Compiles shared package to CJS |
| `pnpm typecheck` | `/workspace` (root) | Typechecks all packages |
| `pnpm lint` | `/workspace` (root) | Lints all packages |
| `pnpm --filter backend test` | `/workspace` (root) | Runs backend tests |
| `pnpm dev` | `/workspace` (root) | Starts frontend + backend |
| `./hotfix.sh` | `/workspace` (root) | Git hotfix helper |
| `./release.sh` | `/workspace` (root) | Git release helper |

## Pre-commit

```
# from /workspace (root)
pnpm verify
```
(= shared build → typecheck → all tests → lint, `&&`-chained. The shared build comes first because typecheck and tests read `packages/shared/dist`.)

## Production architecture — Vercel proxy (important)

All `/api/*` requests in production route through a Vercel rewrite (see `apps/frontend/vercel.json`) to the Railway backend. This means:
- **Do NOT set `VITE_API_URL` in Vercel** — leave unset so the frontend defaults to `/api/v1` (same-origin via proxy)
- **Hardcode the Railway hostname in `vercel.json`** — Vercel does not substitute user-defined env vars in rewrite destinations; `$RAILWAY_BACKEND_URL` silently fails with DNS_HOSTNAME_NOT_FOUND
- **Set `CORS_ORIGIN`** and **`VERCEL_PROJECT_SLUG`** on Railway — needed for local dev and fallback

Setting `VITE_API_URL` to the Railway URL directly bypasses the proxy → CORS errors + broken refresh cookies.

## Before Making Changes

1. Read the relevant docs first — they contain decisions, context, and constraints
2. Check `docs/project-state.md` for the current inventory and what's been built
3. Verify your plan aligns with the architecture before writing code
4. Ask before making structural changes (new layers, new dependencies, new patterns)
5. Check `docs/skills` to see if there are skills related to teh work that can make it quicker to accurately and efficiently complete the task


## After Each Completed Step

After finishing any numbered step or subtask (e.g. completing 5C, finishing Step 4):

1. Update `docs/CHANGELOG.md` — add version notes
2. Update `docs/PROJECT_STATE.md` — update phases list and deferred items if new ones are added or old ones were completed with this task.
3. If any relevant changes to the Deployment process, Update `docs/DEPLOYMENT.md`
4. Add a task description and explanation with code examples and locations of those code changes to `docs/release-notes/` directory.

Do this before reporting the step as done to the user.


## Create Skill Files for Repeated Patterns

If you find yourself doing the same kind of task more than twice, create a skill file. Skills capture reusable patterns, templates, and checklists so the workbench (and you) can do them consistently.

Skill file locations:
- `/mnt/skills/user/` — user-created skills (read by Claude Code automatically)
- `docs/skills/` — (checked into the repo)

A skill file should include:
- **When to use it** — the trigger conditions
- **Step-by-step process** — the exact actions to take
- **Templates/boilerplate** — code that gets reused each time
- **Checklist** — what to verify when done
- **Files involved** — which files to create or modify


---
---
<!-- The Oracle StoryGen — story side-saddle. Added by install.sh. Remove this section and the story/ folder to unmount. -->

# Story Side-Saddle — The Oracle StoryGen

This project carries a **story-exploration rig** alongside its main work. It lives entirely under
**`story/`** and is **self-contained**: it never touches the rest of the repo, and the rest of the repo
never depends on it. Mount it to grow a story, a world, a set of ideas beside the code; unmount by
deleting `story/` and this section.

> **The rig's own docs are the authority.** This section is only the map.
> **Read first when doing story work:** `story/documents/README.md` (the front door). Ways of speech:
> `story/documents/craft/user-manual.md`. Move prompts: `story/documents/craft/interface.md`. Operating
> reference: `story/documents/craft/craft-reference.md`. Formal model (pipeline · materials · tokens ·
> canon, machine-readable): `story/model.json`.
>
> **All rig paths are relative to `story/`.** Where the docs say `documents/craft/…`, `garden/…`,
> `compost-heap/…`, read `story/documents/craft/…`, `story/garden/…`, `story/compost-heap/…`.

## Posture — the rig is companion-first (it overrides this project's default *for story work only*)

Whatever this project's default posture is for its main work, **story work runs companion-first**: the
writer holds the pen. You are a thinking partner — you think together, surface connections, react — and
you do **not** write the story. One exception: a **Boost** is the single scoped moment you take the pen to
turn ideas into one voiced **story block**, then hand it straight back. An **Edit** pass is form-only and
applies nothing without the writer's yes. (This changes nothing about how you work on the project's code.)

## The moves (full detail in the rig docs)

- **Three vectors — name which you're in:** **Ponder** (generate; incl. **Collide** two tokens →
  metaphor), **Bridge** (connect, find gaps), **Render** (structure faithfully, no invention; a mature
  garden cluster → a thread).
- **The lens:** the **story** is what the viewer's lens witnesses; **Act Zero** is the seed outside it.
- **The pipeline (directory = how PROCESSED, not what about):** `story/compost-heap/` (raw, frozen) →
  `story/garden/` (the living graph of linked notes) → `story/documents/story/` (canon) → a **story block**
  carried out to the manuscript (external, yours).
- **WIP — optional, orthogonal to the pipeline:** `story/wip/` may hold a draft of the *actual* piece the
  writer shares in to be worked against — not the manuscript, not a pipeline stage, never presumed in sync.
  Never edit a WIP in place: propose edits in a `story/wip/<wip>-machinima.md` sidecar (locations mapped in
  its front-matter). Fully optional — the folder may stay empty.
- **Boost:** on request, one voiced story block, then the pen's back. Say **"menu"** to open the console.

## Non-negotiables

- **Never touch the manuscript** — it's external and the writer's; the rig persists only ideas, blocks, an
  optional shared WIP, and derived data.
- **A WIP is not the manuscript** — it's a copy the writer pushes in (optional, possibly stale, never synced
  either way). Never edit it in place; propose edits in a `story/wip/<wip>-machinima.md` sidecar.
- **`story/compost-heap/` is frozen** — never edit a dump; react in a `<source>-machinima.md` sidecar.
- **Never silently plant or overwrite** — plant garden notes only as a move's output or on request, tag
  `author:`, never overwrite a writer-authored note (propose side-by-side; they accept).
- **Keep the rig in its lane** — `story/` is sealed off from the project's build, tests, and code.
