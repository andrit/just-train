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
# Output (gitignored): db-backups/drift/{prod,code}.sql and drift.diff
#
# Run from apps/backend:
#   createdb trainer_ci_drift          # once
#   SCRATCH_URL=postgresql://localhost:5432/trainer_ci_drift ./scripts/schema-drift.sh
#   (put user:password@ in SCRATCH_URL if your local Postgres needs it)

set -euo pipefail

: "${SCRATCH_URL:?Set SCRATCH_URL to a local database whose name ends in _ci_drift}"

scratch_db="${SCRATCH_URL##*/}"
scratch_db="${scratch_db%%\?*}"
if [[ "$scratch_db" != *_ci_drift ]]; then
  echo "Refusing: scratch database name must end in _ci_drift (got '$scratch_db')." >&2
  exit 1
fi

read -rsp "Prod URL (DATABASE_PUBLIC_URL from Railway): " PROD_URL
echo

out="$(cd "$(dirname "$0")/../../.." && pwd)/db-backups/drift"
mkdir -p "$out"

flags=(--schema-only --no-owner --no-privileges --exclude-schema=drizzle)

# Drops lines that differ between any two dumps even when the schemas match:
# version banners and the per-dump random \restrict token (pg_dump 17.6+/16.10+).
clean() { grep -vE '^-- Dumped (from|by)|^\\(un)?restrict '; }

echo "== versions"
echo "pg_dump:      $(pg_dump --version)"
echo "prod server:  $(psql "$PROD_URL" -Atc 'show server_version')"
echo "local server: $(psql "$SCRATCH_URL" -Atc 'show server_version')"

echo "== dumping prod schema"
pg_dump "${flags[@]}" "$PROD_URL" | clean > "$out/prod.sql"

echo "== rebuilding scratch from the code (drizzle-kit push)"
psql -q "$SCRATCH_URL" -c 'DROP SCHEMA IF EXISTS drizzle CASCADE; DROP SCHEMA public CASCADE; CREATE SCHEMA public;'
TEST_DATABASE_URL="$SCRATCH_URL" pnpm exec drizzle-kit push --config drizzle.ci.config.ts

echo "== dumping code schema"
pg_dump "${flags[@]}" "$SCRATCH_URL" | clean > "$out/code.sql"

echo "== diff (prod → code)"
if diff -u "$out/prod.sql" "$out/code.sql" > "$out/drift.diff"; then
  echo "NO DRIFT: prod matches the code."
else
  echo "DRIFT: $(grep -c '^[-+][^-+]' "$out/drift.diff") changed lines → $out/drift.diff"
fi
