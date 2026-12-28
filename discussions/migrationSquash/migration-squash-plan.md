# Migration chain squash + CI migration gate — Task Plan
**Goal:** the repo can rebuild the database from empty, prod's migration record is true again, and CI
fails when a schema change ships without a migration or a migration can't apply.
**Written:** 2026-12-28
**Source:** workbench note `modeA-note-migration-chain-and-gates.md` (2026-12-21), vetted 2026-12-28.
**Status:** FROZEN 2026-12-28 (finalized; see the end). The clean plan was
transcribed to `.workbench/designer/current/task-plan-migration-squash.md` and this file is frozen.

## Vetted facts (2026-12-28)
- CI builds its test database with `drizzle-kit push` (`ci.yml:104-107` → `test:db:prepare`), so
  `apps/backend/drizzle/*.sql` never runs in CI.
- `0000_baseline.sql` is one comment line. `0001` adds a foreign key to `trainers`, which no
  migration creates, so migrate-from-empty fails.
- **Prod's `drizzle.__drizzle_migrations` holds 2 rows: 0000 and 0001.** 0002–0012 (2026-07-28 →
  2026-11-13) were applied by hand (`docs/sql/` + push) and never recorded. Running
  `drizzle-kit migrate` on prod today would replay all 11 and fail. Four have no guards (0005, 0009,
  0011, 0012). It runs in one transaction, so the failure rolls back.
- Migrator (read from the installed drizzle-orm 0.30.10 source; drizzle-kit 0.21.4 calls it): reads only
  the newest `created_at`, runs every file whose journal `when` is later, **never checks the hash**.
- The two deploy procedures disagree: `docs/DEPLOYMENT.md:122-130` says `drizzle-kit migrate`;
  practice (e.g. the 2026-11-13 consent release note) is hand SQL → `drizzle-kit generate`, with no migrate.

## Approach (squash)
Let **drizzle-kit write the new baseline from the code** (move the old chain aside, run
`drizzle-kit generate` into an empty folder). That gives one `0000` with the full schema and a
snapshot that agrees with it, so later `generate` runs diff correctly. First prove prod equals
that schema. Then record the new baseline as applied in prod with **one** row whose
`created_at` = the new baseline's journal `when`. The old 13 files stay in git history.

**Rejected:**
- *Use a prod `pg_dump` as the baseline.* Its snapshot wouldn't match, and the dump carries
  owners, grants and the `drizzle` schema. Keep `pg_dump` for the comparison only.
- *Rebuild 0000 as the June schema and record 0002–0012 in prod.* It needs a hand-reconstructed
  June schema, and the chain would still miss whatever the hand SQL did outside the migrations.

## Tasks
1. **Drift report: prod vs code** *(medium)*
   What: a schema-only dump of prod (USER runs it; flags: `--schema-only --no-owner --no-privileges
   --exclude-schema=drizzle`) compared with a scratch database built from the code with `push` (same
   dump flags). The report lists every difference, and the writer decides which side wins for each.
   **Gate:** stop here if prod ≠ code. Fix the drift first, as its own change.
   Depends on: none

2. **Generate the new baseline** *(medium)*
   What: move `drizzle/` aside (kept in git history), then run `drizzle-kit generate` from the code →
   new `0000_<name>.sql` + snapshot + journal. Then compare a scratch database built by `migrate`
   from empty with the `push`-built one from task 1, using the same dump flags. They must be identical.
   Depends on: 1

3. **Prod record row** *(low — USER runs, BEGIN…ROLLBACK first)*
   What: a `docs/sql/record-migration-baseline-squash.sql` that inserts one row
   (`hash` = sha256 of the new baseline file, `created_at` = its journal `when`). After it lands,
   `drizzle-kit migrate` on prod is a no-op. Applies to any other long-lived database that
   gets migrated (the local dev DB is built by push, so it's exempt).
   Depends on: 2

4. **CI migration gate** *(medium)*
   What: in the db lane, replace `push` with:
   (a) `drizzle-kit generate` must produce no new file (`git status --porcelain drizzle/` empty).
   This catches a schema change without a migration, the `templates.type` incident;
   (b) empty database → `drizzle-kit migrate` must succeed;
   (c) a second `migrate` must be a no-op;
   (d) the db test lane then runs on the **migrated** schema, the same thing prod runs.
   Depends on: 2

5. **Prove the gate fails** *(low)*
   What: on a scratch branch, (a) add a column without a migration → step (a) red; (b) break a
   migration's SQL → step (b) red. Record both red runs in the release note.
   Depends on: 4

6. **One deploy procedure in the docs** *(low)*
   What: rewrite `docs/DEPLOYMENT.md`'s schema section. `drizzle-kit migrate` is the only schema
   path to prod; it runs **before** the code push, which keeps the "column add: SQL first" ordering.
   `docs/sql/` is for data fixes only. Also: CLAUDE.md build rule 5 + the command table,
   CHANGELOG, PROJECT_STATE, release note in `docs/release-notes/`.
   Depends on: 3, 4

## Execution order
1 → 2 → 3 and 4 in parallel → 5 → 6. Task 1 is a hard gate: generating a baseline before proving
prod = code would bake the drift in. Task 3 waits until task 2's file is committed, so its
`when` is final.

## Unknowns
- **Drift size.** Prod has taken 11 hand-applied changes plus the 2026-07 push incident. Task 1 may
  find differences (indexes, constraints, defaults written in `docs/sql/` but not in the schema files).
- **`drizzle-kit generate` in CI.** 0.21 can prompt on ambiguous renames (a drop + add). With no TTY
  it might hang instead of failing. Check in task 5. Fallback: `drizzle-kit check` + a timeout.
- **Where the scratch databases run.** The container has no app Postgres. Tasks 1–2 likely run on
  the user's machine or in a CI branch run. Decide at task 1.

## Out of scope (separate tasks)
- gitleaks at pre-commit + CI (already the G10 user gate) and the dependency gate (osv-scanner +
  new-package check). These are item 9 of the workbench note; do them after this plan.
- The drizzle 0.30 → 0.45 upgrade (last in the maintenance queue). It's easier after this plan, because
  the CI gate will catch migration breaks.

---
**FROZEN 2026-12-28.** The writer said "execute". The clean plan is at
`.workbench/designer/current/task-plan-migration-squash.md` (task #33). Changes go there from now on.
A real change of direction reopens this file with a dated reply, and the plan is transcribed again.
