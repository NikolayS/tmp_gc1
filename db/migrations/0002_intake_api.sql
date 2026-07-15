-- 0002_intake_api.sql
-- Game Changers intake: the PostgREST-facing surface.
--
-- Anonymous clients get exactly two things:
--   * public.questionnaire_question -- read-only question copy, published only
--   * public.submit_intake(...)     -- transactional SECURITY DEFINER write path
--
-- Nothing here can return a phone number or an answer.

BEGIN;

-- ---------------------------------------------------------------------------
-- Read: question copy for published questionnaires
-- ---------------------------------------------------------------------------

-- security_invoker is left at its default (false), so the view runs with the
-- privileges of its owner. That is what lets anon read question copy without
-- ever holding a grant on the intake schema.
CREATE OR REPLACE VIEW public.questionnaire_question AS
  SELECT
    q.slug           AS questionnaire_slug,
    q.title          AS questionnaire_title,
    qn.code,
    qn.position,
    qn.prompt,
    qn.help_text,
    qn.answer_type,
    qn.options
    -- Every question listed here must be answered: see intake.question.
  FROM intake.question qn
  JOIN intake.questionnaire q ON q.id = qn.questionnaire_id
  WHERE q.status = 'published'
  ORDER BY q.slug, qn.position;

COMMENT ON VIEW public.questionnaire_question IS
  'Public, read-only question copy for published questionnaires. Contains no PII.';

-- ---------------------------------------------------------------------------
-- Write: the one and only submission path
-- ---------------------------------------------------------------------------

-- POST /rpc/submit_intake
--   {"questionnaire_slug": "...", "phone": "...", "answers": [{"question_code": "...", "value": "..."}, ...]}
-- -> "6f1c...uuid"
--
-- Returns an opaque submission id and nothing else. Every failure mode raises,
-- which rolls the whole call back -- a submission never exists without its full
-- set of answers.
CREATE OR REPLACE FUNCTION public.submit_intake(
  questionnaire_slug text,
  phone              text,
  answers            jsonb
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
  v_questionnaire intake.questionnaire%ROWTYPE;
  v_phone         text;
  v_submission_id uuid;
  v_count         integer;
  v_distinct      integer;
  v_inserted      integer;
BEGIN
  -- --- questionnaire ------------------------------------------------------
  SELECT * INTO v_questionnaire
    FROM intake.questionnaire q
   WHERE q.slug = questionnaire_slug
     AND q.status = 'published';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'questionnaire is not available for submission'
      USING ERRCODE = 'invalid_parameter_value',
            DETAIL  = 'No published questionnaire matches the requested slug.';
  END IF;

  -- --- phone (sensitive) --------------------------------------------------
  -- Never echo the input back: error text can land in logs and proxies.
  v_phone := intake.normalize_phone(phone);
  IF v_phone IS NULL THEN
    RAISE EXCEPTION 'phone must be a valid international number in E.164 format'
      USING ERRCODE = 'invalid_parameter_value',
            HINT    = 'Include the country code, for example +14155550123.';
  END IF;

  -- --- answers: shape -----------------------------------------------------
  IF answers IS NULL OR jsonb_typeof(answers) <> 'array' THEN
    RAISE EXCEPTION 'answers must be a JSON array'
      USING ERRCODE = 'invalid_parameter_value';
  END IF;

  IF EXISTS (
    SELECT 1 FROM jsonb_array_elements(answers) AS e
     WHERE jsonb_typeof(e.value) <> 'object'
        OR nullif(btrim(coalesce(e.value ->> 'question_code', '')), '') IS NULL
        OR nullif(btrim(coalesce(e.value ->> 'value', '')), '') IS NULL
  ) THEN
    RAISE EXCEPTION 'each answer must be an object with a non-empty question_code and value'
      USING ERRCODE = 'invalid_parameter_value';
  END IF;

  IF EXISTS (
    SELECT 1 FROM jsonb_array_elements(answers) AS e
     WHERE length(btrim(e.value ->> 'value')) > 4000
  ) THEN
    RAISE EXCEPTION 'an answer value exceeds the 4000 character limit'
      USING ERRCODE = 'invalid_parameter_value';
  END IF;

  -- --- answers: exactly N, no duplicates ----------------------------------
  SELECT count(*), count(DISTINCT btrim(e.value ->> 'question_code'))
    INTO v_count, v_distinct
    FROM jsonb_array_elements(answers) AS e;

  IF v_count <> v_questionnaire.expected_question_count THEN
    RAISE EXCEPTION 'expected exactly % answers, received %',
      v_questionnaire.expected_question_count, v_count
      USING ERRCODE = 'invalid_parameter_value';
  END IF;

  IF v_distinct <> v_count THEN
    RAISE EXCEPTION 'answers contain a duplicate question_code'
      USING ERRCODE = 'invalid_parameter_value';
  END IF;

  -- --- submission ---------------------------------------------------------
  BEGIN
    INSERT INTO intake.submission (questionnaire_id, phone_e164)
    VALUES (v_questionnaire.id, v_phone)
    RETURNING id INTO v_submission_id;
  EXCEPTION WHEN unique_violation THEN
    RAISE EXCEPTION 'a submission already exists for this phone number'
      USING ERRCODE = 'unique_violation',
            DETAIL  = 'Each phone number may answer a questionnaire once.';
  END;

  -- --- answers ------------------------------------------------------------
  -- The join drops any question_code that is not part of this questionnaire,
  -- so an unknown or foreign code shows up as a short row count below.
  INSERT INTO intake.answer (submission_id, question_id, questionnaire_id, value)
  SELECT v_submission_id, qn.id, v_questionnaire.id, btrim(e.value ->> 'value')
    FROM jsonb_array_elements(answers) AS e
    JOIN intake.question qn
      ON qn.questionnaire_id = v_questionnaire.id
     AND qn.code = btrim(e.value ->> 'question_code');

  GET DIAGNOSTICS v_inserted = ROW_COUNT;

  IF v_inserted <> v_questionnaire.expected_question_count THEN
    RAISE EXCEPTION 'one or more question_code values do not belong to this questionnaire'
      USING ERRCODE = 'invalid_parameter_value';
  END IF;

  RETURN v_submission_id;
END;
$$;

COMMENT ON FUNCTION public.submit_intake(text, text, jsonb) IS
  'Transactional intake submission. Returns an opaque submission uuid; never returns phone or answers.';

-- ---------------------------------------------------------------------------
-- Least privilege
-- ---------------------------------------------------------------------------

-- A SECURITY DEFINER function is EXECUTE-to-PUBLIC by default. It must not be.
REVOKE ALL ON FUNCTION public.submit_intake(text, text, jsonb) FROM PUBLIC;
REVOKE ALL ON TABLE public.questionnaire_question FROM PUBLIC;

-- Helper functions live in intake/ and are not part of the API surface.
REVOKE ALL ON FUNCTION intake.is_e164(text) FROM PUBLIC;
REVOKE ALL ON FUNCTION intake.normalize_phone(text) FROM PUBLIC;

-- Grant to the PostgREST roles *if this cluster has them*. A vanilla
-- PostgreSQL instance has none of them, and this migration must still apply.
DO $grants$
DECLARE
  v_role text;
BEGIN
  FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = v_role) THEN
      EXECUTE format('GRANT USAGE ON SCHEMA public TO %I', v_role);
      EXECUTE format('GRANT SELECT ON TABLE public.questionnaire_question TO %I', v_role);
      EXECUTE format('GRANT EXECUTE ON FUNCTION public.submit_intake(text, text, jsonb) TO %I', v_role);

      -- Deliberately NOT granted: USAGE on schema intake, or any privilege on
      -- intake.questionnaire / question / submission / answer. Even
      -- service_role reaches the data through a deliberate grant, not by
      -- default.
      RAISE NOTICE 'intake: granted API access to role %', v_role;
    ELSE
      RAISE NOTICE 'intake: role % not present, skipping grants', v_role;
    END IF;
  END LOOP;
END;
$grants$;

COMMIT;
