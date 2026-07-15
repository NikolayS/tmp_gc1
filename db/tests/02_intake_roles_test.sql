-- 02_intake_roles_test.sql
-- Privilege checks for the PostgREST roles (anon / authenticated / service_role).
--
--   psql -v ON_ERROR_STOP=1 -f db/tests/02_intake_roles_test.sql
--
-- Only meaningful on a cluster that has those roles (Supabase, or a PostgREST
-- deployment that created them). On a vanilla instance the whole file is a
-- no-op, which is exactly the compatibility claim the migrations make.
--
-- Must be run by a role that may SET ROLE to anon (e.g. the migration owner).

\set ON_ERROR_STOP on
\set QUIET on
SET client_min_messages = warning;

SELECT NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'anon') AS skip_roles \gset

\if :skip_roles
\echo '  02_intake_roles_test.sql: role "anon" absent, skipping (vanilla PostgreSQL)'
\quit
\endif

-- Passing checks have nothing to say; errors still reach stderr.
\o /dev/null

CREATE OR REPLACE FUNCTION pg_temp.ok(p_condition boolean, p_label text)
RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'FAIL: %', p_label USING ERRCODE = 'raise_exception';
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION pg_temp.rejects(p_label text, p_sql text, p_errcode text DEFAULT NULL)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_state text;
BEGIN
  BEGIN
    EXECUTE p_sql;
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE;
    IF p_errcode IS NOT NULL AND v_state <> p_errcode THEN
      RAISE EXCEPTION 'FAIL: % (expected SQLSTATE %, got %)', p_label, p_errcode, v_state
        USING ERRCODE = 'raise_exception';
    END IF;
    RETURN;
  END;
  RAISE EXCEPTION 'FAIL: % (statement succeeded but must be rejected)', p_label
    USING ERRCODE = 'raise_exception';
END;
$$;

-- ---------------------------------------------------------------------------
-- Fixture
-- ---------------------------------------------------------------------------

BEGIN;
INSERT INTO intake.questionnaire (slug, title, status, expected_question_count)
VALUES ('test-roles', 'Test Roles', 'published', 8);

INSERT INTO intake.question (questionnaire_id, code, position, prompt)
SELECT q.id, 'q' || i, i, 'Test question ' || i
  FROM intake.questionnaire q CROSS JOIN generate_series(1, 8) AS i
 WHERE q.slug = 'test-roles';
COMMIT;

CREATE OR REPLACE FUNCTION pg_temp.answers()
RETURNS jsonb LANGUAGE sql AS $$
  SELECT jsonb_agg(jsonb_build_object('question_code', 'q' || i, 'value', 'answer ' || i))
    FROM generate_series(1, 8) AS i;
$$;

-- ---------------------------------------------------------------------------
-- Grants are exactly what we intend
-- ---------------------------------------------------------------------------

DO $$
DECLARE
  v_role text;
BEGIN
  FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role'] LOOP
    CONTINUE WHEN NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = v_role);

    -- Allowed: the API surface.
    PERFORM pg_temp.ok(
      has_function_privilege(v_role, 'public.submit_intake(text, text, jsonb)', 'EXECUTE'),
      v_role || ': may execute submit_intake');
    PERFORM pg_temp.ok(
      has_table_privilege(v_role, 'public.questionnaire_question', 'SELECT'),
      v_role || ': may read question copy');

    -- Denied: everything underneath it.
    PERFORM pg_temp.ok(
      NOT has_schema_privilege(v_role, 'intake', 'USAGE'),
      v_role || ': has no USAGE on schema intake');

    PERFORM pg_temp.ok(
      NOT has_table_privilege(v_role, 'intake.submission', 'SELECT')
      AND NOT has_table_privilege(v_role, 'intake.submission', 'INSERT')
      AND NOT has_table_privilege(v_role, 'intake.submission', 'UPDATE')
      AND NOT has_table_privilege(v_role, 'intake.submission', 'DELETE'),
      v_role || ': has no privileges on intake.submission');

    PERFORM pg_temp.ok(
      NOT has_table_privilege(v_role, 'intake.answer', 'SELECT')
      AND NOT has_table_privilege(v_role, 'intake.questionnaire', 'SELECT')
      AND NOT has_table_privilege(v_role, 'intake.question', 'SELECT'),
      v_role || ': cannot read any intake base table');

    PERFORM pg_temp.ok(
      NOT has_table_privilege(v_role, 'public.questionnaire_question', 'INSERT'),
      v_role || ': cannot write through the public view');

    PERFORM pg_temp.ok(
      NOT has_function_privilege(v_role, 'intake.normalize_phone(text)', 'EXECUTE'),
      v_role || ': cannot execute intake helper functions');
  END LOOP;
END;
$$;

-- ---------------------------------------------------------------------------
-- Behaviour as anon, the role PostgREST uses for an unauthenticated visitor
-- ---------------------------------------------------------------------------

SET ROLE anon;

DO $$
DECLARE
  v_id uuid;
BEGIN
  PERFORM pg_temp.ok(current_user = 'anon', 'anon: SET ROLE took effect');

  -- Read the question copy.
  PERFORM pg_temp.ok(
    (SELECT count(*) FROM public.questionnaire_question WHERE questionnaire_slug = 'test-roles') = 8,
    'anon: can read published question copy');

  -- Submit, and get back nothing but an opaque id.
  v_id := public.submit_intake('test-roles', '+1 415 555 0777', pg_temp.answers());
  PERFORM pg_temp.ok(v_id IS NOT NULL, 'anon: can submit through the RPC');
END;
$$;

-- The base tables are unreachable, including the one holding the phone number.
SELECT pg_temp.rejects('anon: cannot read intake.submission',
  $$SELECT 1 FROM intake.submission$$, '42501');
SELECT pg_temp.rejects('anon: cannot read intake.answer',
  $$SELECT 1 FROM intake.answer$$, '42501');
SELECT pg_temp.rejects('anon: cannot read intake.questionnaire',
  $$SELECT 1 FROM intake.questionnaire$$, '42501');
SELECT pg_temp.rejects('anon: cannot read intake.question',
  $$SELECT 1 FROM intake.question$$, '42501');
SELECT pg_temp.rejects('anon: cannot insert into intake.submission',
  $$INSERT INTO intake.submission (questionnaire_id, phone_e164)
    VALUES (gen_random_uuid(), '+14155550001')$$, '42501');
SELECT pg_temp.rejects('anon: cannot call intake.normalize_phone',
  $$SELECT intake.normalize_phone('+14155550123')$$, '42501');
-- Two independent reasons this fails: anon holds SELECT only, and the view
-- joins two tables so it is not auto-updatable. PostgreSQL reports the latter
-- first (55000), which is why this is not 42501.
SELECT pg_temp.rejects('anon: cannot write through the public view',
  $$INSERT INTO public.questionnaire_question (questionnaire_slug, code, position, prompt)
    VALUES ('test-roles', 'q9', 9, 'nope')$$, '55000');

-- Rejections still behave as anon.
SELECT pg_temp.rejects('anon: bad phone is rejected',
  $$SELECT public.submit_intake('test-roles', '555-0123', pg_temp.answers())$$, '22023');
SELECT pg_temp.rejects('anon: duplicate phone is rejected',
  $$SELECT public.submit_intake('test-roles', '+14155550777', pg_temp.answers())$$, '23505');

RESET ROLE;

-- service_role is the privileged PostgREST role, but this migration still does
-- not hand it the PII tables.
SELECT NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'service_role') AS skip_service \gset

\if :skip_service
\echo '  (service_role absent, skipping its behavioural checks)'
\else
SET ROLE service_role;
SELECT pg_temp.rejects('service_role: cannot read intake.submission',
  $$SELECT 1 FROM intake.submission$$, '42501');
SELECT pg_temp.rejects('service_role: cannot read intake.answer',
  $$SELECT 1 FROM intake.answer$$, '42501');
RESET ROLE;
\endif

-- ---------------------------------------------------------------------------
-- Cleanup
-- ---------------------------------------------------------------------------

BEGIN;
DELETE FROM intake.submission
 WHERE questionnaire_id IN (SELECT id FROM intake.questionnaire WHERE slug = 'test-roles');
DELETE FROM intake.question
 WHERE questionnaire_id IN (SELECT id FROM intake.questionnaire WHERE slug = 'test-roles');
DELETE FROM intake.questionnaire WHERE slug = 'test-roles';
COMMIT;

\o
\echo '  02_intake_roles_test.sql: all checks passed'
