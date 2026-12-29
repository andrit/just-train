# scripts/lib/schema-dump.sh — shared helpers for the schema scripts (sourced, not run).
# Used by schema-drift.sh (prod vs code) and migration-check.sh (migrate vs push).

# Same flags on every side, so two dumps differ only where the schemas differ.
DUMP_FLAGS=(--schema-only --no-owner --no-privileges --exclude-schema=drizzle)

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

# dump_normalized <url> <file-prefix> → <prefix>.sql (raw) and <prefix>.norm (compared)
dump_normalized() {
  pg_dump "${DUMP_FLAGS[@]}" "$1" | clean > "$2.sql"
  normalize < "$2.sql" > "$2.norm"
}

count_tables() {
  psql "$1" -Atc "select count(*) from information_schema.tables where table_schema='public' and table_type='BASE TABLE'"
}

# Empties a scratch database. Callers must have checked the name guard first.
wipe_scratch() {
  # client_min_messages hides the per-object "drop cascades to …" notices; warnings and errors still show.
  psql -q "$1" -c 'SET client_min_messages = warning; DROP SCHEMA IF EXISTS drizzle CASCADE; DROP SCHEMA public CASCADE; CREATE SCHEMA public;'
}

# require_db_suffix <url> <suffix> — refuse any database whose name doesn't end in <suffix>.
require_db_suffix() {
  local db="${1##*/}"
  db="${db%%\?*}"
  if [[ "$db" != *"$2" ]]; then
    echo "Refusing: database name must end in $2 (got '$db')." >&2
    exit 1
  fi
}

# drizzle-kit can print an error and still exit 0, so callers check results, not exit codes.
require_tables() {
  local n
  n="$(count_tables "$1")"
  if [[ "$n" -eq 0 ]]; then
    echo "FAILED: $2 built no tables (see the drizzle-kit output above)." >&2
    exit 1
  fi
  echo "$n"
}

# The schema files import enums from @trainer-app/shared, so drizzle-kit needs its compiled build.
# Callers run from apps/backend.
require_shared_build() {
  if [[ ! -f ../../packages/shared/dist/index.js ]]; then
    echo "Refusing: packages/shared is not built. From the repo root run:" >&2
    echo "  pnpm --filter @trainer-app/shared build" >&2
    exit 1
  fi
}
