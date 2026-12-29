# Migration squash — one generated baseline, one schema path, a CI gate that can fail

**Date:** 2026-12-28 → 2026-12-29 · **Scope:** backend migrations + CI + deploy docs + prod record (no app behaviour change)
**Task:** workbench #33 · **Plan:** `.workbench/designer/current/task-plan-migration-squash.md`
**Discussion (frozen, depth + reasoning):** `discussions/migrationSquash/migration-squash-plan.md`

## The problem

- Prod's `drizzle.__drizzle_migrations` held two rows (`0000` 1781835873057, `0001` 1781976060507).
  Migrations `0002`–`0012` reached prod by hand (`docs/sql/`) and were never recorded.
- drizzle-orm 0.30.10's migrator (verified in `pg-core/dialect.js`) reads only the **newest
  `created_at`** and runs every journal entry with a later `when`, in one transaction, never checking
  hashes. So `drizzle-kit migrate` on prod would have replayed 11 migrations and failed.
- `docs/DEPLOYMENT.md` said "run migrate"; practice was "hand SQL, then generate". CI built its test
  database with `push`, so nothing ever executed the chain — the old `0000_baseline.sql` was a comment.

## What shipped

### 1. Drift report — `apps/backend/scripts/schema-drift.sh`
Read-only against prod. Prod URL by hidden prompt (never on disk). Rebuilds a scratch DB (name must
end `_ci_drift`) with `push`, dumps both with
`--schema-only --no-owner --no-privileges --exclude-schema=drizzle`, strips version noise (banners,
pg_dump 17.6+ `\restrict` tokens), normalizes column order, diffs. Guards: scratch and prod major
versions must match; shared package must be built; **an empty scratch gives no verdict** (drizzle-kit
can print an error and exit 0 — that produced a false "602 changed lines" once).

Found three real differences; each was traced in git before choosing a side:

| Difference | History | Resolution |
|---|---|---|
| 6 indexes in code, not prod | in code since `6acd56e` (2026-05-11), never applied | added to prod (`docs/sql/reconcile-prod-to-code-2026-12-28.sql`) |
| FK `exercise_muscles_exercise_id_fkey` | artifact of hand SQL in `535d8a7` | renamed to drizzle's name, same file |
| enum values `building`, `partial` | added to types only (`14c601e`), never set | removed from the code + 400 tests (`cabb634`) |

Result: **NO DRIFT**.

### 2. New baseline — `apps/backend/drizzle/0000_baseline.sql` (`b28b92e`)
`drizzle-kit generate --name baseline` into an empty folder: 23 tables, 22 enums, 14 indexes, 29 FKs,
88 statements, every one guarded (`IF NOT EXISTS` or `DO … EXCEPTION WHEN duplicate_object`).
Journal `when` 1798492502231; sha256 `7e898deac8e2…`. The old 13 files live in git history (`cabb634`).

`apps/backend/scripts/migration-check.sh` (helpers shared with the drift script in
`scripts/lib/schema-dump.sh`):
```bash
# PUSH_URL must end _ci_push, MIGRATE_URL _ci_migrate
wipe_scratch "$PUSH_URL";    drizzle-kit push    → reference schema
wipe_scratch "$MIGRATE_URL"; drizzle-kit migrate → chain from empty
diff normalized dumps                     # must be identical
rows in __drizzle_migrations == journal entries
drizzle-kit migrate again                 # rows and schema unchanged
```

### 3. Prod record — `docs/sql/record-migration-baseline-squash.sql`
One guarded `INSERT` (hash = file sha256, `created_at` = journal `when`), ends in `ROLLBACK`.
Prod now ends in `1798492502231` (row id 4 — id 3 was the rolled-back dry run; sequences don't roll
back). `drizzle-kit migrate` against prod ran clean, and the drift script still said NO DRIFT.

### 4. CI gate — `.github/workflows/ci.yml` (`9e97807`, first green run 2026-12-29)
```yaml
services: postgres: image: postgres:18          # was 16; prod is 18.7
- name: "Migration gate: every schema change has a migration"   # condensed; see ci.yml
  run: |
    timeout 120 pnpm --filter backend exec drizzle-kit generate
    [ -z "$(git status --porcelain -- apps/backend/drizzle)" ] || exit 1
- name: Install Postgres 18 client             # pg_dump >= server major
- name: "Migration gate: the chain builds the code's schema"
  run: apps/backend/scripts/migration-check.sh
```
`test:db:prepare` (`apps/backend/package.json`) is now `drizzle-kit migrate`, so the ownership matrix
runs on the schema prod runs.

### 5. The gate was proven able to fail (2026-12-29, local)
- **A:** temporary `body_parts.gate_control_probe` column → `generate` wrote
  `ALTER TABLE "body_parts" ADD COLUMN "gate_control_probe" text;` → non-empty porcelain → red.
- **B:** baseline default `rest_duration_seconds` 90 → 91 → `migrate` reported **success**;
  migration-check step 3 failed naming exactly that line. Both reverted; baseline hash restored.
- Normalizer positive controls: two swapped columns → 0 diff lines; an added enum value → exactly one line.

### 6. One procedure — `docs/DEPLOYMENT.md` 1d, `CLAUDE.md` rule 5 + command table
Generate → commit with the schema change → `drizzle-kit migrate` on prod **before** the code push →
`schema-drift.sh` NO DRIFT → push. `docs/sql/` is for data fixes only. The "DO NOT RUN" warning is gone.

## Alternatives rejected (from the discussion)

- **A prod `pg_dump` as the baseline.** Its snapshot wouldn't match `generate`'s view, and the dump
  carries owners, grants and the `drizzle` schema. `pg_dump` is kept for comparison only.
- **Rebuild `0000` as the June schema and record `0002`–`0012` in prod.** Needs a hand-reconstructed
  June schema, and the chain would still miss whatever the hand SQL did outside the migrations.
- **Keep `push` for the CI test database.** It never runs the chain, which is how the hollow baseline
  went unnoticed.

## Operator lessons

- zsh `read -p` is a coprocess flag: use `read -rs "VAR?Prompt: "`. `read -rs` with no prompt
  silently eats the next pasted line.
- drizzle-kit exit codes are not evidence; check results (table counts, row counts, dumps).
- Migrate's "applied successfully" prints whether or not it did anything — count rows instead.

## Out of scope (still open)
- drizzle-orm 0.30 → 0.45 / drizzle-kit upgrade.
- gitleaks + dependency gate in CI.
