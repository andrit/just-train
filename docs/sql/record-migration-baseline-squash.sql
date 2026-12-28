-- TrainerApp — record the squashed migration baseline as applied in prod (task #33 step 3)
-- 2026-12-28
--
-- The migration chain was squashed into one generated baseline, apps/backend/drizzle/0000_baseline.sql
-- (journal `when` 1798492502231 = 2026-12-28 21:15:02 UTC). Prod already has that exact schema:
-- the drift script reported NO DRIFT after docs/sql/reconcile-prod-to-code-2026-12-28.sql, and
-- migration-check.sh proved the baseline builds the same schema from empty.
--
-- drizzle's migrator (drizzle-orm 0.30.10) reads only the newest created_at in
-- drizzle.__drizzle_migrations and runs every journal entry with a later `when`. Prod's newest
-- row is 1781976060507 (old 0001), so without this row `drizzle-kit migrate` would try to run the
-- baseline against existing tables. One row with created_at = the baseline's `when` marks it
-- applied. The hash is the sha256 of the file's text, as the migrator computes it; the migrator
-- never compares it, but recording the real value keeps the table honest.
--
-- The two old rows stay as history. Guarded, so a re-run inserts nothing.
--
-- PROD (Railway): URL from Railway -> Postgres -> Variables -> DATABASE_PUBLIC_URL (never save it).
-- Dry run (the file ends in ROLLBACK):
--   psql "<DATABASE_PUBLIC_URL>" -f docs/sql/record-migration-baseline-squash.sql
-- Apply without editing the file:
--   F=docs/sql/record-migration-baseline-squash.sql
--   sed 's/^ROLLBACK;/COMMIT;/' "$F" | psql "<DATABASE_PUBLIC_URL>"

\set ON_ERROR_STOP on

BEGIN;

INSERT INTO drizzle.__drizzle_migrations (hash, created_at)
SELECT '7e898deac8e2f224f0c5e27f14136d6199509a29c8da9ecf25886278c55967cc', 1798492502231
WHERE NOT EXISTS (
  SELECT 1 FROM drizzle.__drizzle_migrations WHERE created_at = 1798492502231
);

-- Report: expect 3 rows, the newest being 1798492502231 (the baseline).
SELECT id, created_at, left(hash, 12) AS hash
FROM drizzle.__drizzle_migrations
ORDER BY created_at;

ROLLBACK;  -- change to COMMIT to apply
