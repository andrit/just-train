#!/usr/bin/env bash
# schema-drift.sh — compare prod's live schema with the schema the code builds.
#
# Task #33, step 1 (migration squash plan: .workbench/designer/current/task-plan-migration-squash.md).
# Read-only against prod: it runs pg_dump --schema-only there, nothing else.
#
# What it does:
#   1. Asks for the prod URL (hidden input; never written to disk or shell history).
#   2. Wipes and rebuilds a LOCAL scratch database from the code with `drizzle-kit push`.
#      Safety: the scratch database name must end in `_ci_drift`, or the script refuses.
#   3. Dumps both schemas with identical flags, strips version-only noise, and diffs them.
#
# Output (gitignored): db-backups/drift/{prod,code}.sql (raw dumps), {prod,code}.norm (compared), drift.diff
#
# Versions: pg_dump must be >= the prod server (prod is Postgres 18), and the scratch server
# should match prod's major version, or the diff fills with version-only differences.
# Set PG_BIN to the folder holding a matching pg_dump/psql (default: whatever is on PATH).
#
# Run from apps/backend (scratch = throwaway Postgres 18 in Docker on port 5433):
#   brew install postgresql@18
#   docker run -d --name trainer-drift -p 5433:5432 \
#     -e POSTGRES_PASSWORD=drift -e POSTGRES_DB=trainer_ci_drift postgres:18
#   export PG_BIN="$(brew --prefix postgresql@18)/bin"
#   export SCRATCH_URL=postgresql://postgres:drift@localhost:5433/trainer_ci_drift
#   ./scripts/schema-drift.sh
# Afterwards: docker rm -f trainer-drift

set -euo pipefail

: "${SCRATCH_URL:?Set SCRATCH_URL to a local database whose name ends in _ci_drift}"

scratch_db="${SCRATCH_URL##*/}"
scratch_db="${scratch_db%%\?*}"
if [[ "$scratch_db" != *_ci_drift ]]; then
  echo "Refusing: scratch database name must end in _ci_drift (got '$scratch_db')." >&2
  exit 1
fi

# The schema files import enums from @trainer-app/shared, so push needs its compiled build.
shared_dist="$(dirname "$0")/../../../packages/shared/dist/index.js"
if [[ ! -f "$shared_dist" ]]; then
  echo "Refusing: packages/shared is not built. From the repo root run:" >&2
  echo "  pnpm --filter @trainer-app/shared build" >&2
  exit 1
fi

if [[ -n "${PG_BIN:-}" ]]; then
  export PATH="$PG_BIN:$PATH"
fi

read -rsp "Prod URL (DATABASE_PUBLIC_URL from Railway): " PROD_URL
echo

out="$(cd "$(dirname "$0")/../../.." && pwd)/db-backups/drift"
mkdir -p "$out"

flags=(--schema-only --no-owner --no-privileges --exclude-schema=drizzle)

# Drops lines that differ between any two dumps even when the schemas match:
# version banners and the per-dump random \restrict token (pg_dump 17.6+/16.10+).
clean() { grep -vE '^-- Dumped (from|by)|^\\(un)?restrict '; }

# Order-insensitive form for the comparison. Prod got columns by hand (ALTER TABLE ADD, so they
# sit at the end of each table); the code builds them in declaration order. Same schema, different
# order. Each indented line is tagged with the statement it belongs to ("CREATE TABLE public.sets ::
# reps integer"), so an enum value or column stays attached to its type/table, then all lines are
# sorted. Comments, blanks and the scratch-only `public` schema comment are dropped.
normalize() {
  awk '
    /^--/ || /^[[:space:]]*$/            { next }
    /^COMMENT ON SCHEMA public IS/       { next }
    /^[^[:space:]]/ { head = $0; sub(/[ (]*$/, "", head); print $0; next }
    { line = $0; sub(/^[[:space:]]+/, "", line); sub(/,$/, "", line); print head " :: " line }
  ' | sort
}

echo "== versions"
echo "pg_dump:      $(pg_dump --version)"
echo "prod server:  $(psql "$PROD_URL" -Atc 'show server_version')"
echo "local server: $(psql "$SCRATCH_URL" -Atc 'show server_version')"

prod_major="$(psql "$PROD_URL" -Atc 'show server_version_num')"
local_major="$(psql "$SCRATCH_URL" -Atc 'show server_version_num')"
if [[ "${prod_major:0:2}" != "${local_major:0:2}" ]]; then
  echo "Refusing: scratch server major version (${local_major:0:2}) differs from prod (${prod_major:0:2})." >&2
  echo "The diff would mix version noise with real drift. See the header for a matching scratch server." >&2
  exit 1
fi

echo "== dumping prod schema"
pg_dump "${flags[@]}" "$PROD_URL" | clean > "$out/prod.sql"

echo "== rebuilding scratch from the code (drizzle-kit push)"
psql -q "$SCRATCH_URL" -c 'DROP SCHEMA IF EXISTS drizzle CASCADE; DROP SCHEMA public CASCADE; CREATE SCHEMA public;'
TEST_DATABASE_URL="$SCRATCH_URL" pnpm exec drizzle-kit push --config drizzle.ci.config.ts

# drizzle-kit can print an error and still exit 0, so check the result, not the exit code:
# an empty scratch database must never be reported as "drift".
count_tables() {
  psql "$1" -Atc "select count(*) from information_schema.tables where table_schema='public' and table_type='BASE TABLE'"
}
prod_tables="$(count_tables "$PROD_URL")"
code_tables="$(count_tables "$SCRATCH_URL")"
echo "tables: prod=$prod_tables code=$code_tables"
if [[ "$code_tables" -eq 0 ]]; then
  echo "FAILED: push built no tables (see the drizzle-kit output above). No verdict." >&2
  exit 1
fi

echo "== dumping code schema"
pg_dump "${flags[@]}" "$SCRATCH_URL" | clean > "$out/code.sql"

normalize < "$out/prod.sql" > "$out/prod.norm"
normalize < "$out/code.sql" > "$out/code.norm"

echo "== diff (prod → code, column order ignored)"
if diff -u "$out/prod.norm" "$out/code.norm" > "$out/drift.diff"; then
  echo "NO DRIFT: prod matches the code."
else
  echo "DRIFT: $(grep -c '^[-+][^-+]' "$out/drift.diff") changed lines → $out/drift.diff"
fi
