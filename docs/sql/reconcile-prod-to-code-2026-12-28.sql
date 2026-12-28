-- TrainerApp — reconcile prod's schema to the code (migration squash, task #33 step 1)
-- 2026-12-28
--
-- The drift report (apps/backend/scripts/schema-drift.sh, prod vs a database built from the code)
-- found three real differences. History showed the code changed first in each case and the
-- hand-SQL path never carried the change to prod. Two are fixed here; the third (enum values
-- 'building' / 'partial' that nothing ever set) was fixed by removing them from the code instead.
--
--   1. Six indexes defined in the code since 2026-05-11 (commit 6acd56e) never reached prod.
--      Performance only. Names and columns match apps/backend/src/db/schema/sessions.ts exactly.
--   2. exercise_muscles' foreign key: docs/sql/add-exercise-muscles.sql declared it inline, so
--      Postgres auto-named it exercise_muscles_exercise_id_fkey; the code (migration 0010) names it
--      exercise_muscles_exercise_id_exercises_id_fk. Same behaviour. Renamed so future generated
--      migrations can find it by the code's name.
--
-- Additive + a rename. No data is touched. Each statement is guarded, so a re-run is a no-op.
-- Prod tables are small; plain CREATE INDEX (brief write lock) is fine at this size.
--
-- PROD (Railway): get the URL from Railway -> Postgres -> Variables -> DATABASE_PUBLIC_URL
-- (do NOT save it to a file). Dry run first (the file ends in ROLLBACK):
--   psql "<DATABASE_PUBLIC_URL>" -f docs/sql/reconcile-prod-to-code-2026-12-28.sql
-- Check the report at the end, then change ROLLBACK to COMMIT and run it again.
-- Afterwards re-run the drift script: it must print NO DRIFT.

\set ON_ERROR_STOP on

BEGIN;

-- ── 1. Indexes ───────────────────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS sessions_trainer_id_idx           ON public.sessions USING btree (trainer_id);
CREATE INDEX IF NOT EXISTS sessions_client_id_idx            ON public.sessions USING btree (client_id);
CREATE INDEX IF NOT EXISTS sessions_status_idx               ON public.sessions USING btree (status);
CREATE INDEX IF NOT EXISTS sessions_trainer_client_date_idx  ON public.sessions USING btree (trainer_id, client_id, date);
CREATE INDEX IF NOT EXISTS sets_session_exercise_id_idx      ON public.sets     USING btree (session_exercise_id);
CREATE INDEX IF NOT EXISTS sets_created_at_idx               ON public.sets     USING btree (created_at);

-- ── 2. Foreign key name (only if the old name is present) ────────────────────
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'exercise_muscles_exercise_id_fkey'
      AND conrelid = 'public.exercise_muscles'::regclass
  ) THEN
    ALTER TABLE public.exercise_muscles
      RENAME CONSTRAINT exercise_muscles_exercise_id_fkey
      TO exercise_muscles_exercise_id_exercises_id_fk;
  END IF;
END $$;

-- ── Report: expect 6 index rows and 1 constraint row with the new name ───────
SELECT indexname
FROM pg_indexes
WHERE schemaname = 'public'
  AND indexname IN (
    'sessions_trainer_id_idx', 'sessions_client_id_idx', 'sessions_status_idx',
    'sessions_trainer_client_date_idx', 'sets_session_exercise_id_idx', 'sets_created_at_idx'
  )
ORDER BY indexname;

SELECT conname
FROM pg_constraint
WHERE conrelid = 'public.exercise_muscles'::regclass
  AND contype = 'f';

ROLLBACK;  -- change to COMMIT to apply
