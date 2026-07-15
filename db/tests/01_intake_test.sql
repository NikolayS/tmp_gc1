-- 01_intake_test.sql
-- Deterministic verification of the intake schema and RPC.
--
--   psql -v ON_ERROR_STOP=1 -f db/tests/01_intake_test.sql
--
-- Runs against a fresh instance with db/migrations/*.sql applied. Every check
-- either passes silently or aborts the script. Test data is removed at the end,
-- so the script is re-runnable and leaves the database as it found it.
--
-- Needs no PostgREST roles: see 02_intake_roles_test.sql for those.

\set ON_ERROR_STOP on
\timing off
\set QUIET on
SET client_min_messages = warning;

-- Passing checks have nothing to say. Failures raise, and errors still reach
-- stderr, so a silent run is a green run.
\o /dev/null

-- ---------------------------------------------------------------------------
-- Assertion helpers
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION pg_temp.ok(p_condition boolean, p_label text)
RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'FAIL: %', p_label USING ERRCODE = 'raise_exception';
  END IF;
END;
$$;

-- Asserts that p_sql is rejected, optionally with a specific SQLSTATE.
CREATE OR REPLACE FUNCTION pg_temp.rejects(p_label text, p_sql text, p_errcode text DEFAULT NULL)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_state text;
BEGIN
  BEGIN
    EXECUTE p_sql;
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE;
    IF v_state = 'P0001' AND p_errcode IS DISTINCT FROM 'P0001' THEN
      -- A bare raise_exception here is almost always a nested assertion firing.
      RAISE EXCEPTION 'FAIL: % (unexpected assertion inside the statement)', p_label
        USING ERRCODE = 'raise_exception';
    END IF;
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
-- Fixtures: two published questionnaires, 8 questions each
-- ---------------------------------------------------------------------------

BEGIN;

INSERT INTO intake.questionnaire (slug, title, status, expected_question_count)
VALUES ('test-intake-a', 'Test Intake A', 'published', 8),
       ('test-intake-b', 'Test Intake B', 'published', 8);

INSERT INTO intake.question (questionnaire_id, code, position, prompt)
SELECT q.id, 'q' || i, i, 'Test question ' || i
  FROM intake.questionnaire q
 CROSS JOIN generate_series(1, 8) AS i
 WHERE q.slug IN ('test-intake-a', 'test-intake-b');

-- Commits only if the deferred "published => exactly 8 questions" trigger holds.
COMMIT;

-- Reusable well-formed answer payload for test-intake-a.
CREATE OR REPLACE FUNCTION pg_temp.answers(p_count integer DEFAULT 8, p_prefix text DEFAULT 'q')
RETURNS jsonb LANGUAGE sql AS $$
  SELECT coalesce(jsonb_agg(jsonb_build_object(
           'question_code', p_prefix || i,
           'value',         'answer ' || i)), '[]'::jsonb)
    FROM generate_series(1, p_count) AS i;
$$;

-- ---------------------------------------------------------------------------
-- Migration / seed shape
-- ---------------------------------------------------------------------------

DO $$
DECLARE
  v_id       uuid;
  v_status   text;
  v_expected integer;
  v_questions integer;
BEGIN
  SELECT id, status, expected_question_count
    INTO v_id, v_status, v_expected
    FROM intake.questionnaire WHERE slug = 'gamechangers-intake';

  PERFORM pg_temp.ok(v_id IS NOT NULL, 'seed: gamechangers-intake exists');
  PERFORM pg_temp.ok(v_status = 'draft', 'seed: questionnaire ships as draft');
  PERFORM pg_temp.ok(v_expected = 8, 'seed: expects exactly 8 questions');

  SELECT count(*) INTO v_questions FROM intake.question WHERE questionnaire_id = v_id;
  PERFORM pg_temp.ok(v_questions = 0, 'seed: no invented question copy');
END;
$$;

-- There is no is_required flag anywhere. submit_intake demands an answer to
-- every defined question, so a column advertising optional questions would
-- promise something the RPC refuses to honour. Re-adding it means designing
-- optional-question semantics that keep the exactly-N rule coherent.
DO $$
DECLARE
  v_found text;
BEGIN
  SELECT string_agg(table_schema || '.' || table_name, ', ')
    INTO v_found
    FROM information_schema.columns
   WHERE column_name = 'is_required'
     AND table_schema IN ('intake', 'public');

  PERFORM pg_temp.ok(v_found IS NULL,
    'no is_required flag: optional questions are not expressible (found on: '
    || coalesce(v_found, '-') || ')');
END;
$$;

-- The submit RPC must be SECURITY DEFINER with a pinned search_path.
DO $$
DECLARE
  v_secdef  boolean;
  v_config  text[];
BEGIN
  SELECT p.prosecdef, p.proconfig
    INTO v_secdef, v_config
    FROM pg_catalog.pg_proc p
    JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname = 'public' AND p.proname = 'submit_intake';

  PERFORM pg_temp.ok(v_secdef, 'submit_intake is SECURITY DEFINER');
  PERFORM pg_temp.ok(
    v_config @> ARRAY['search_path=pg_catalog, pg_temp'],
    'submit_intake pins search_path (got: ' || coalesce(array_to_string(v_config, ','), 'NULL') || ')');
END;
$$;

-- Deferred constraint triggers fire at COMMIT, once the RPC has returned and
-- the session is back to being anon. They must be SECURITY DEFINER or every
-- anonymous submission fails at commit with "permission denied for schema
-- intake". Regression guard: this was a real bug.
DO $$
DECLARE
  v_bad text;
BEGIN
  SELECT string_agg(p.proname, ', ')
    INTO v_bad
    FROM pg_catalog.pg_proc p
    JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname = 'intake'
     AND p.proname IN ('enforce_answer_count', 'enforce_published_question_count')
     AND NOT p.prosecdef;

  PERFORM pg_temp.ok(v_bad IS NULL,
    'constraint trigger functions are SECURITY DEFINER (not: ' || coalesce(v_bad, '-') || ')');
END;
$$;

-- EXECUTE must not be open to PUBLIC on the SECURITY DEFINER function.
DO $$
BEGIN
  PERFORM pg_temp.ok(
    NOT has_function_privilege('public', 'public.submit_intake(text, text, jsonb)', 'EXECUTE'),
    'submit_intake is not executable by PUBLIC');
  PERFORM pg_temp.ok(
    NOT has_schema_privilege('public', 'intake', 'USAGE'),
    'intake schema is not usable by PUBLIC');
  PERFORM pg_temp.ok(
    NOT has_table_privilege('public', 'intake.submission', 'SELECT'),
    'intake.submission is not readable by PUBLIC');
END;
$$;

-- RLS is on for every base table.
DO $$
DECLARE
  v_unprotected text;
BEGIN
  SELECT string_agg(c.relname, ', ')
    INTO v_unprotected
    FROM pg_catalog.pg_class c
    JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
   WHERE n.nspname = 'intake' AND c.relkind = 'r' AND NOT c.relrowsecurity;

  PERFORM pg_temp.ok(v_unprotected IS NULL,
    'RLS enabled on all intake tables (missing: ' || coalesce(v_unprotected, '-') || ')');
END;
$$;

-- ---------------------------------------------------------------------------
-- Happy path
-- ---------------------------------------------------------------------------

DO $$
DECLARE
  v_submission_id uuid;
  v_phone         text;
  v_answers       integer;
  v_slug          text;
BEGIN
  v_submission_id := public.submit_intake(
    'test-intake-a', '+1 (415) 555-0123', pg_temp.answers());

  PERFORM pg_temp.ok(v_submission_id IS NOT NULL, 'submit: returns a submission id');

  SELECT s.phone_e164, q.slug
    INTO v_phone, v_slug
    FROM intake.submission s
    JOIN intake.questionnaire q ON q.id = s.questionnaire_id
   WHERE s.id = v_submission_id;

  PERFORM pg_temp.ok(v_phone = '+14155550123', 'submit: stores canonical E.164 (got ' || v_phone || ')');
  PERFORM pg_temp.ok(v_slug = 'test-intake-a', 'submit: attaches to the right questionnaire');

  SELECT count(*) INTO v_answers FROM intake.answer WHERE submission_id = v_submission_id;
  PERFORM pg_temp.ok(v_answers = 8, 'submit: stores exactly 8 answers');
END;
$$;

-- The RPC returns a bare uuid: there is no column through which phone or an
-- answer could leak.
DO $$
DECLARE
  v_rettype text;
BEGIN
  SELECT pg_catalog.format_type(p.prorettype, NULL)
    INTO v_rettype
    FROM pg_catalog.pg_proc p
    JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname = 'public' AND p.proname = 'submit_intake';

  PERFORM pg_temp.ok(v_rettype = 'uuid', 'submit_intake returns uuid only (got ' || v_rettype || ')');
END;
$$;

-- '00' international prefix normalises too.
DO $$
DECLARE
  v_id    uuid;
  v_phone text;
BEGIN
  v_id := public.submit_intake('test-intake-a', '0044 20 7946 0958', pg_temp.answers());
  SELECT phone_e164 INTO v_phone FROM intake.submission WHERE id = v_id;
  PERFORM pg_temp.ok(v_phone = '+442079460958', 'submit: 00-prefix normalises to + (got ' || v_phone || ')');
END;
$$;

-- The same phone may answer a *different* questionnaire.
DO $$
BEGIN
  PERFORM public.submit_intake('test-intake-b', '+14155550123', pg_temp.answers());
  PERFORM pg_temp.ok(
    (SELECT count(*) FROM intake.submission WHERE phone_e164 = '+14155550123') = 2,
    'submit: one phone may answer two different questionnaires');
END;
$$;

-- ---------------------------------------------------------------------------
-- Rejections: phone
-- ---------------------------------------------------------------------------

SELECT pg_temp.rejects('phone: national format without country code',
  $$SELECT public.submit_intake('test-intake-a', '415-555-0199', pg_temp.answers())$$, '22023');

SELECT pg_temp.rejects('phone: NULL',
  $$SELECT public.submit_intake('test-intake-a', NULL, pg_temp.answers())$$, '22023');

SELECT pg_temp.rejects('phone: empty',
  $$SELECT public.submit_intake('test-intake-a', '   ', pg_temp.answers())$$, '22023');

SELECT pg_temp.rejects('phone: leading zero country code',
  $$SELECT public.submit_intake('test-intake-a', '+0415555019', pg_temp.answers())$$, '22023');

SELECT pg_temp.rejects('phone: too short for E.164',
  $$SELECT public.submit_intake('test-intake-a', '+141555', pg_temp.answers())$$, '22023');

SELECT pg_temp.rejects('phone: too long for E.164',
  $$SELECT public.submit_intake('test-intake-a', '+14155550123456789', pg_temp.answers())$$, '22023');

SELECT pg_temp.rejects('phone: letters',
  $$SELECT public.submit_intake('test-intake-a', '+1415CALLNOW', pg_temp.answers())$$, '22023');

-- Duplicate phone, written differently, same questionnaire.
SELECT pg_temp.rejects('phone: duplicate submission per questionnaire',
  $$SELECT public.submit_intake('test-intake-a', '+1 415 555 0123', pg_temp.answers())$$, '23505');

-- ---------------------------------------------------------------------------
-- Rejections: answers
-- ---------------------------------------------------------------------------

SELECT pg_temp.rejects('answers: too few (7)',
  $$SELECT public.submit_intake('test-intake-a', '+14155551001', pg_temp.answers(7))$$, '22023');

SELECT pg_temp.rejects('answers: too many (9)',
  $$SELECT public.submit_intake('test-intake-a', '+14155551002', pg_temp.answers(9))$$, '22023');

SELECT pg_temp.rejects('answers: empty array',
  $$SELECT public.submit_intake('test-intake-a', '+14155551003', '[]'::jsonb)$$, '22023');

SELECT pg_temp.rejects('answers: NULL',
  $$SELECT public.submit_intake('test-intake-a', '+14155551004', NULL)$$, '22023');

SELECT pg_temp.rejects('answers: not an array',
  $$SELECT public.submit_intake('test-intake-a', '+14155551005', '{"question_code":"q1"}'::jsonb)$$, '22023');

SELECT pg_temp.rejects('answers: duplicate question_code',
  $$SELECT public.submit_intake('test-intake-a', '+14155551006',
      pg_temp.answers(7) || jsonb_build_array(jsonb_build_object('question_code','q1','value','dupe')))$$, '22023');

SELECT pg_temp.rejects('answers: unknown question_code',
  $$SELECT public.submit_intake('test-intake-a', '+14155551007',
      pg_temp.answers(7) || jsonb_build_array(jsonb_build_object('question_code','not-a-question','value','x')))$$, '22023');

-- A code that exists, but on another questionnaire.
SELECT pg_temp.rejects('answers: raw question id is not accepted',
  $$SELECT public.submit_intake('test-intake-a', '+14155551008',
      pg_temp.answers(7) || jsonb_build_array(jsonb_build_object(
        'question_code', (SELECT id::text FROM intake.question
                           WHERE questionnaire_id = (SELECT id FROM intake.questionnaire WHERE slug='test-intake-a')
                             AND code = 'q8'),
        'value', 'x')))$$, '22023');

SELECT pg_temp.rejects('answers: blank value',
  $$SELECT public.submit_intake('test-intake-a', '+14155551009',
      pg_temp.answers(7) || jsonb_build_array(jsonb_build_object('question_code','q8','value','   ')))$$, '22023');

SELECT pg_temp.rejects('answers: missing value key',
  $$SELECT public.submit_intake('test-intake-a', '+14155551010',
      pg_temp.answers(7) || jsonb_build_array(jsonb_build_object('question_code','q8')))$$, '22023');

SELECT pg_temp.rejects('answers: element is not an object',
  $$SELECT public.submit_intake('test-intake-a', '+14155551011',
      pg_temp.answers(7) || '["just a string"]'::jsonb)$$, '22023');

SELECT pg_temp.rejects('answers: value over 4000 chars',
  $$SELECT public.submit_intake('test-intake-a', '+14155551012',
      pg_temp.answers(7) || jsonb_build_array(jsonb_build_object(
        'question_code','q8','value', repeat('x', 4001))))$$, '22023');

-- ---------------------------------------------------------------------------
-- Rejections: questionnaire
-- ---------------------------------------------------------------------------

SELECT pg_temp.rejects('questionnaire: unknown slug',
  $$SELECT public.submit_intake('no-such-questionnaire', '+14155552001', pg_temp.answers())$$, '22023');

SELECT pg_temp.rejects('questionnaire: draft is not open for submission',
  $$SELECT public.submit_intake('gamechangers-intake', '+14155552002', pg_temp.answers())$$, '22023');

-- ---------------------------------------------------------------------------
-- Failed submissions leave nothing behind
-- ---------------------------------------------------------------------------

DO $$
BEGIN
  PERFORM pg_temp.ok(
    NOT EXISTS (SELECT 1 FROM intake.submission WHERE phone_e164 LIKE '+1415555100%'
                                                   OR phone_e164 LIKE '+1415555200%'),
    'rejected submissions are rolled back entirely');
  PERFORM pg_temp.ok(
    NOT EXISTS (SELECT 1 FROM intake.answer a
                 WHERE NOT EXISTS (SELECT 1 FROM intake.submission s WHERE s.id = a.submission_id)),
    'no orphaned answers');
END;
$$;

-- ---------------------------------------------------------------------------
-- Base-table invariants: hold even for a privileged direct writer
-- ---------------------------------------------------------------------------

-- Wrong answer count is caught by the deferred constraint trigger, not just by
-- the RPC. SET CONSTRAINTS ALL IMMEDIATE forces the commit-time check early.
SELECT pg_temp.rejects('direct write: submission with 7 answers is rejected at commit',
  $sql$
    DO $inner$
    DECLARE v_qid uuid; v_sid uuid;
    BEGIN
      SELECT id INTO v_qid FROM intake.questionnaire WHERE slug = 'test-intake-a';
      INSERT INTO intake.submission (questionnaire_id, phone_e164)
      VALUES (v_qid, '+14155553001') RETURNING id INTO v_sid;
      INSERT INTO intake.answer (submission_id, question_id, questionnaire_id, value)
      SELECT v_sid, q.id, v_qid, 'x' FROM intake.question q
       WHERE q.questionnaire_id = v_qid AND q.code <> 'q8';
      SET CONSTRAINTS ALL IMMEDIATE;
    END;
    $inner$
  $sql$, '23000');

SELECT pg_temp.rejects('direct write: submission with 9 answers is rejected at commit',
  $sql$
    DO $inner$
    DECLARE v_qid uuid; v_bid uuid; v_sid uuid;
    BEGIN
      SELECT id INTO v_qid FROM intake.questionnaire WHERE slug = 'test-intake-a';
      SELECT id INTO v_bid FROM intake.questionnaire WHERE slug = 'test-intake-b';
      INSERT INTO intake.submission (questionnaire_id, phone_e164)
      VALUES (v_qid, '+14155553002') RETURNING id INTO v_sid;
      INSERT INTO intake.answer (submission_id, question_id, questionnaire_id, value)
      SELECT v_sid, q.id, v_qid, 'x' FROM intake.question q WHERE q.questionnaire_id = v_qid;
      -- a 9th answer, borrowed from the other questionnaire
      INSERT INTO intake.answer (submission_id, question_id, questionnaire_id, value)
      SELECT v_sid, q.id, v_qid, 'x' FROM intake.question q
       WHERE q.questionnaire_id = v_bid AND q.code = 'q1';
      SET CONSTRAINTS ALL IMMEDIATE;
    END;
    $inner$
  $sql$);

-- The composite FK makes cross-questionnaire answers structurally impossible.
SELECT pg_temp.rejects('direct write: answer pointing at another questionnaire''s question',
  $sql$
    DO $inner$
    DECLARE v_qid uuid; v_bid uuid; v_sid uuid; v_foreign uuid;
    BEGIN
      SELECT id INTO v_qid FROM intake.questionnaire WHERE slug = 'test-intake-a';
      SELECT id INTO v_bid FROM intake.questionnaire WHERE slug = 'test-intake-b';
      SELECT id INTO v_foreign FROM intake.question WHERE questionnaire_id = v_bid AND code = 'q1';
      INSERT INTO intake.submission (questionnaire_id, phone_e164)
      VALUES (v_qid, '+14155553003') RETURNING id INTO v_sid;
      -- claims questionnaire A, but the question belongs to B
      INSERT INTO intake.answer (submission_id, question_id, questionnaire_id, value)
      VALUES (v_sid, v_foreign, v_qid, 'x');
    END;
    $inner$
  $sql$, '23503');

-- One answer per question per submission.
SELECT pg_temp.rejects('direct write: duplicate answer for one question',
  $sql$
    DO $inner$
    DECLARE v_qid uuid; v_sid uuid; v_q1 uuid;
    BEGIN
      SELECT id INTO v_qid FROM intake.questionnaire WHERE slug = 'test-intake-a';
      SELECT id INTO v_q1 FROM intake.question WHERE questionnaire_id = v_qid AND code = 'q1';
      INSERT INTO intake.submission (questionnaire_id, phone_e164)
      VALUES (v_qid, '+14155553004') RETURNING id INTO v_sid;
      INSERT INTO intake.answer (submission_id, question_id, questionnaire_id, value)
      VALUES (v_sid, v_q1, v_qid, 'first'), (v_sid, v_q1, v_qid, 'second');
    END;
    $inner$
  $sql$, '23505');

-- Non-E.164 cannot be written even directly.
SELECT pg_temp.rejects('direct write: non-E.164 phone violates the CHECK',
  $sql$
    DO $inner$
    BEGIN
      INSERT INTO intake.submission (questionnaire_id, phone_e164)
      SELECT id, '415-555-0123' FROM intake.questionnaire WHERE slug = 'test-intake-a';
    END;
    $inner$
  $sql$, '23514');

-- A questionnaire cannot be published with the wrong number of questions.
SELECT pg_temp.rejects('publish: questionnaire with 3 questions but expecting 8',
  $sql$
    DO $inner$
    DECLARE v_qid uuid;
    BEGIN
      INSERT INTO intake.questionnaire (slug, title, status, expected_question_count)
      VALUES ('test-intake-bad', 'Bad', 'published', 8) RETURNING id INTO v_qid;
      INSERT INTO intake.question (questionnaire_id, code, position, prompt)
      SELECT v_qid, 'q' || i, i, 'p' FROM generate_series(1, 3) AS i;
      SET CONSTRAINTS ALL IMMEDIATE;
    END;
    $inner$
  $sql$, '23000');

-- Removing a question from a published questionnaire is caught too. Uses its
-- own fixture: on a questionnaire that already has answers, the FK from
-- intake.answer would reject the DELETE first and we would not be exercising
-- the count trigger at all.
SELECT pg_temp.rejects('publish: deleting a question from a published questionnaire',
  $sql$
    DO $inner$
    DECLARE v_qid uuid;
    BEGIN
      INSERT INTO intake.questionnaire (slug, title, status, expected_question_count)
      VALUES ('test-intake-c', 'Test Intake C', 'published', 8) RETURNING id INTO v_qid;
      INSERT INTO intake.question (questionnaire_id, code, position, prompt)
      SELECT v_qid, 'q' || i, i, 'p' FROM generate_series(1, 8) AS i;
      SET CONSTRAINTS ALL IMMEDIATE;   -- 8 questions: valid so far

      DELETE FROM intake.question WHERE questionnaire_id = v_qid AND code = 'q8';
      SET CONSTRAINTS ALL IMMEDIATE;   -- 7 questions: must fail
    END;
    $inner$
  $sql$, '23000');

-- Question ordering and codes are unique per questionnaire.
SELECT pg_temp.rejects('question: duplicate position within a questionnaire',
  $$INSERT INTO intake.question (questionnaire_id, code, position, prompt)
    SELECT id, 'q9', 1, 'dupe position' FROM intake.questionnaire WHERE slug = 'test-intake-a'$$, '23505');

SELECT pg_temp.rejects('question: duplicate code within a questionnaire',
  $$INSERT INTO intake.question (questionnaire_id, code, position, prompt)
    SELECT id, 'q1', 99, 'dupe code' FROM intake.questionnaire WHERE slug = 'test-intake-a'$$, '23505');

-- ---------------------------------------------------------------------------
-- Public view exposes copy, never PII
-- ---------------------------------------------------------------------------

DO $$
DECLARE
  v_cols text;
BEGIN
  PERFORM pg_temp.ok(
    (SELECT count(*) FROM public.questionnaire_question WHERE questionnaire_slug = 'test-intake-a') = 8,
    'view: exposes the 8 questions of a published questionnaire');

  PERFORM pg_temp.ok(
    NOT EXISTS (SELECT 1 FROM public.questionnaire_question WHERE questionnaire_slug = 'gamechangers-intake'),
    'view: hides draft questionnaires');

  SELECT string_agg(column_name, ',' ORDER BY column_name)
    INTO v_cols
    FROM information_schema.columns
   WHERE table_schema = 'public' AND table_name = 'questionnaire_question'
     AND column_name IN ('phone', 'phone_e164', 'value', 'id');

  PERFORM pg_temp.ok(v_cols IS NULL,
    'view: exposes no phone/answer/id columns (found: ' || coalesce(v_cols, '-') || ')');
END;
$$;

-- ---------------------------------------------------------------------------
-- Cleanup
-- ---------------------------------------------------------------------------

BEGIN;
DELETE FROM intake.submission
 WHERE questionnaire_id IN (SELECT id FROM intake.questionnaire WHERE slug LIKE 'test-intake%');
DELETE FROM intake.question
 WHERE questionnaire_id IN (SELECT id FROM intake.questionnaire WHERE slug LIKE 'test-intake%');
DELETE FROM intake.questionnaire WHERE slug LIKE 'test-intake%';
COMMIT;

DO $$
BEGIN
  PERFORM pg_temp.ok((SELECT count(*) FROM intake.submission) = 0, 'cleanup: no submissions left');
  PERFORM pg_temp.ok((SELECT count(*) FROM intake.answer) = 0, 'cleanup: no answers left');
END;
$$;

\o
\echo '  01_intake_test.sql: all checks passed'
