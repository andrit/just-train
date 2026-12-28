#!/usr/bin/env bash
# migration-check.sh — prove the migration chain builds exactly the schema the code defines.
#
# Task #33 step 2 (plan: .workbench/designer/current/task-plan-migration-squash.md); written so CI
# can reuse it (step 4). Never touches prod. No prompts.
#
#   1. PUSH_URL    ← `drizzle-kit push` from the code (the reference).
#   2. MIGRATE_URL ← `drizzle-kit migrate` from EMPTY (what a rebuild or new environment gets).
#   3. The two schemas must be identical (column order ignored, same as schema-drift.sh).
#   4. Every journal entry must be recorded in MIGRATE_URL's drizzle.__drizzle_migrations.
#   5. A second `migrate` must change nothing (same record count, same schema).
# Exit 0 = all five hold. Anything else is a failure with the reason printed.
#
# Safety: both databases are wiped first, so their names must end in _ci_push / _ci_migrate.
#
# Output (gitignored): db-backups/migration-check/
#
# Run from apps/backend (needs packages/shared built; matching Postgres, e.g. the trainer-drift
# Docker container from schema-drift.sh):
#   docker exec trainer-drift createdb -U postgres trainer_ci_push
#   docker exec trainer-drift createdb -U postgres trainer_ci_migrate
#   export PUSH_URL=postgresql://postgres:drift@localhost:5433/trainer_ci_push
#   export MIGRATE_URL=postgresql://postgres:drift@localhost:5433/trainer_ci_migrate
#   ./scripts/migration-check.sh

set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/lib/schema-dump.sh

: "${PUSH_URL:?Set PUSH_URL (database name ending in _ci_push)}"
: "${MIGRATE_URL:?Set MIGRATE_URL (database name ending in _ci_migrate)}"
require_db_suffix "$PUSH_URL" _ci_push
require_db_suffix "$MIGRATE_URL" _ci_migrate
require_shared_build

if [[ -n "${PG_BIN:-}" ]]; then
  export PATH="$PG_BIN:$PATH"
fi

out="$(cd ../.. && pwd)/db-backups/migration-check"
mkdir -p "$out"

journal_entries="$(node -e "console.log(require('./drizzle/meta/_journal.json').entries.length)")"
echo "journal entries: $journal_entries"

migration_rows() { psql "$MIGRATE_URL" -Atc 'select count(*) from drizzle.__drizzle_migrations'; }

echo "== 1. push (reference)"
wipe_scratch "$PUSH_URL"
TEST_DATABASE_URL="$PUSH_URL" pnpm exec drizzle-kit push --config drizzle.ci.config.ts
push_tables="$(require_tables "$PUSH_URL" push)"

echo "== 2. migrate from empty"
wipe_scratch "$MIGRATE_URL"
TEST_DATABASE_URL="$MIGRATE_URL" pnpm exec drizzle-kit migrate --config drizzle.ci.config.ts
migrate_tables="$(require_tables "$MIGRATE_URL" migrate)"
echo "tables: push=$push_tables migrate=$migrate_tables"

echo "== 3. compare schemas"
dump_normalized "$PUSH_URL" "$out/push"
dump_normalized "$MIGRATE_URL" "$out/migrate"
if ! diff -u "$out/push.norm" "$out/migrate.norm" > "$out/migrate-vs-push.diff"; then
  echo "FAILED: migrate-from-empty differs from push → $out/migrate-vs-push.diff" >&2
  exit 1
fi
echo "identical"

echo "== 4. migration record"
rows="$(migration_rows)"
if [[ "$rows" -ne "$journal_entries" ]]; then
  echo "FAILED: $rows migrations recorded, journal has $journal_entries." >&2
  exit 1
fi
echo "$rows recorded = $journal_entries in the journal"

echo "== 5. second migrate is a no-op"
TEST_DATABASE_URL="$MIGRATE_URL" pnpm exec drizzle-kit migrate --config drizzle.ci.config.ts
dump_normalized "$MIGRATE_URL" "$out/migrate-again"
if [[ "$(migration_rows)" -ne "$rows" ]] || ! diff -q "$out/migrate.norm" "$out/migrate-again.norm" > /dev/null; then
  echo "FAILED: the second migrate changed the record or the schema." >&2
  exit 1
fi
echo "no-op"

echo "PASS: the migration chain builds the code's schema from empty, and re-running it is a no-op."
