-- FitMon: iOS app write path
-- Idempotent — safe to run multiple times.
-- Applied automatically by: uv run python -m src.cli setup-db
--
-- The FitMon iOS app cannot hold a Postgres connection, so it talks to
-- Supabase through PostgREST (/rest/v1/rpc/...). PostgREST only exposes the
-- `public` schema, so the two functions below live there and write into the
-- `raw` schema on the caller's behalf.
--
-- Rules kept from the Python ingestion path:
--   * raw rows are exact copies of what the app logged (no cleaning here)
--   * every write is an upsert keyed on client-generated UUIDs, so a retried
--     sync never duplicates a workout, set or heart-rate sample
--   * only signed-in users (role `authenticated`) may call these functions;
--     `anon` and `public` have EXECUTE revoked

-- ---------------------------------------------------------------------------
-- Columns the app needs on existing raw tables
-- ---------------------------------------------------------------------------
ALTER TABLE raw.workout_sessions
ADD COLUMN IF NOT EXISTS source TEXT;           -- 'fitmon_ios' for app rows; NULL for older rows

ALTER TABLE raw.sets
ADD COLUMN IF NOT EXISTS completed_at TIMESTAMPTZ;

-- ---------------------------------------------------------------------------
-- raw.workout_heart_rate
-- One row per heart-rate sample read from HealthKit (Apple Watch) during an
-- app-logged workout. No FK — referential integrity is enforced in dbt tests.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS raw.workout_heart_rate (
    workout_session_id UUID        NOT NULL, -- logical FK → raw.workout_sessions
    sampled_at         TIMESTAMPTZ NOT NULL,
    bpm                NUMERIC(5,1) NOT NULL,
    source             TEXT,                 -- e.g. 'healthkit', 'simulated'
    created_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (workout_session_id, sampled_at)
);

-- ---------------------------------------------------------------------------
-- public.fitmon_log_workout(payload jsonb) → uuid
--
-- payload shape (all ids are client-generated UUIDs):
-- {
--   "workout_session_id": "...", "title": "...", "notes": "...",
--   "started_at": "ISO-8601", "ended_at": "ISO-8601", "duration_seconds": 3600,
--   "exercises": [
--     { "exercise_name": "Lat Pulldown (Machine)", "exercise_notes": "...",
--       "sets": [ { "set_id": "...", "set_number": 1, "set_type": "normal",
--                   "weight_kg": 60, "reps": 10, "rpe": 8.5,
--                   "rest_seconds": 90, "completed_at": "ISO-8601" } ] }
--   ],
--   "heart_rate": [ { "sampled_at": "ISO-8601", "bpm": 128, "source": "healthkit" } ]
-- }
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fitmon_log_workout(payload jsonb)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_session_id  uuid := (payload ->> 'workout_session_id')::uuid;
    v_exercise    jsonb;
    v_set         jsonb;
    v_hr          jsonb;
    v_exercise_id uuid;
BEGIN
    IF v_session_id IS NULL THEN
        RAISE EXCEPTION 'workout_session_id is required';
    END IF;

    INSERT INTO raw.workout_sessions
        (workout_session_id, started_at, ended_at, duration_seconds, notes,
         workout_name, title, source)
    VALUES
        (v_session_id,
         (payload ->> 'started_at')::timestamptz,
         (payload ->> 'ended_at')::timestamptz,
         (payload ->> 'duration_seconds')::integer,
         payload ->> 'notes',
         payload ->> 'title',
         payload ->> 'title',
         'fitmon_ios')
    ON CONFLICT (workout_session_id) DO UPDATE SET
        started_at       = EXCLUDED.started_at,
        ended_at         = EXCLUDED.ended_at,
        duration_seconds = EXCLUDED.duration_seconds,
        notes            = EXCLUDED.notes,
        workout_name     = EXCLUDED.workout_name,
        title            = EXCLUDED.title,
        source           = EXCLUDED.source;

    FOR v_exercise IN SELECT * FROM jsonb_array_elements(coalesce(payload -> 'exercises', '[]'::jsonb))
    LOOP
        -- raw.exercises is keyed on exercise_name; reuse the existing row
        -- (from Hevy/Strong ingestion) when the name already exists.
        INSERT INTO raw.exercises (exercise_name, source)
        VALUES (v_exercise ->> 'exercise_name', 'fitmon_ios')
        ON CONFLICT (exercise_name) DO NOTHING;

        SELECT exercise_id INTO v_exercise_id
          FROM raw.exercises
         WHERE exercise_name = v_exercise ->> 'exercise_name';

        FOR v_set IN SELECT * FROM jsonb_array_elements(coalesce(v_exercise -> 'sets', '[]'::jsonb))
        LOOP
            INSERT INTO raw.sets
                (set_id, workout_session_id, exercise_id, set_number, set_type,
                 weight_kg, reps, rpe, rest_seconds, exercise_notes, completed_at)
            VALUES
                ((v_set ->> 'set_id')::uuid,
                 v_session_id,
                 v_exercise_id,
                 (v_set ->> 'set_number')::integer,
                 v_set ->> 'set_type',
                 (v_set ->> 'weight_kg')::numeric,
                 (v_set ->> 'reps')::integer,
                 (v_set ->> 'rpe')::numeric,
                 (v_set ->> 'rest_seconds')::integer,
                 v_exercise ->> 'exercise_notes',
                 (v_set ->> 'completed_at')::timestamptz)
            ON CONFLICT (set_id) DO UPDATE SET
                exercise_id    = EXCLUDED.exercise_id,
                set_number     = EXCLUDED.set_number,
                set_type       = EXCLUDED.set_type,
                weight_kg      = EXCLUDED.weight_kg,
                reps           = EXCLUDED.reps,
                rpe            = EXCLUDED.rpe,
                rest_seconds   = EXCLUDED.rest_seconds,
                exercise_notes = EXCLUDED.exercise_notes,
                completed_at   = EXCLUDED.completed_at;
        END LOOP;
    END LOOP;

    FOR v_hr IN SELECT * FROM jsonb_array_elements(coalesce(payload -> 'heart_rate', '[]'::jsonb))
    LOOP
        INSERT INTO raw.workout_heart_rate (workout_session_id, sampled_at, bpm, source)
        VALUES (v_session_id,
                (v_hr ->> 'sampled_at')::timestamptz,
                (v_hr ->> 'bpm')::numeric,
                v_hr ->> 'source')
        ON CONFLICT (workout_session_id, sampled_at) DO UPDATE SET
            bpm    = EXCLUDED.bpm,
            source = EXCLUDED.source;
    END LOOP;

    RETURN v_session_id;
END;
$$;

REVOKE ALL ON FUNCTION public.fitmon_log_workout(jsonb) FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'anon') THEN
        EXECUTE 'REVOKE ALL ON FUNCTION public.fitmon_log_workout(jsonb) FROM anon';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'authenticated') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION public.fitmon_log_workout(jsonb) TO authenticated';
    END IF;
END
$$;

-- ---------------------------------------------------------------------------
-- public.fitmon_exercise_catalog() → every exercise name in raw.exercises
-- Lets the app pick up exercises that arrived via Hevy sync after the app's
-- bundled catalogue was generated.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fitmon_exercise_catalog()
RETURNS TABLE (exercise_name text, source text)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT e.exercise_name, e.source
      FROM raw.exercises AS e
     ORDER BY e.exercise_name;
$$;

REVOKE ALL ON FUNCTION public.fitmon_exercise_catalog() FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'anon') THEN
        EXECUTE 'REVOKE ALL ON FUNCTION public.fitmon_exercise_catalog() FROM anon';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'authenticated') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION public.fitmon_exercise_catalog() TO authenticated';
    END IF;
END
$$;

-- ---------------------------------------------------------------------------
-- public.fitmon_previous_sets() → the sets of each exercise's most recent
-- session, for the app's PREVIOUS column. Reads raw tables across all sources
-- (Hevy API, Hevy/Strong CSV, the app itself). Strong CSV "rest" rows
-- (0 reps) are skipped. Ordering within a session uses set_index, then
-- set_number, then created_at, since each source fills a different one.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fitmon_previous_sets()
RETURNS TABLE (
    exercise_name text,
    started_at    timestamptz,
    set_order     bigint,
    weight_kg     numeric,
    reps          integer,
    rpe           numeric
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    WITH set_sessions AS (
        SELECT e.exercise_name,
               w.started_at,
               s.weight_kg,
               s.reps,
               s.rpe,
               s.set_index,
               s.set_number,
               s.created_at,
               dense_rank() OVER (
                   PARTITION BY e.exercise_name
                   ORDER BY w.started_at DESC, w.workout_session_id
               ) AS session_rank
          FROM raw.sets AS s
          JOIN raw.exercises AS e ON e.exercise_id = s.exercise_id
          JOIN raw.workout_sessions AS w ON w.workout_session_id = s.workout_session_id
         WHERE coalesce(s.reps, 0) > 0
    )
    SELECT exercise_name,
           started_at,
           row_number() OVER (
               PARTITION BY exercise_name
               ORDER BY set_index NULLS LAST, set_number NULLS LAST, created_at
           ) AS set_order,
           weight_kg,
           reps,
           rpe
      FROM set_sessions
     WHERE session_rank = 1
     ORDER BY exercise_name, set_order;
$$;

REVOKE ALL ON FUNCTION public.fitmon_previous_sets() FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'anon') THEN
        EXECUTE 'REVOKE ALL ON FUNCTION public.fitmon_previous_sets() FROM anon';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'authenticated') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION public.fitmon_previous_sets() TO authenticated';
    END IF;
END
$$;

-- Ask PostgREST to pick up the new/changed functions right away.
NOTIFY pgrst, 'reload schema';
