-- 0001_intake_core.sql
-- Game Changers intake: private base tables.
--
-- Everything lives in the `intake` schema, which is never granted to anonymous
-- clients. The only supported write path is the SECURITY DEFINER RPC created in
-- 0002_intake_api.sql. Constraints here are the last line of defence: they must
-- hold even if a superuser or service_role writes to the tables directly.

BEGIN;

CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE SCHEMA IF NOT EXISTS intake;

-- No ambient access to the schema. Grants are handed out explicitly below.
REVOKE ALL ON SCHEMA intake FROM PUBLIC;

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

-- Canonical E.164: a leading '+', a non-zero country code digit, then 7..14
-- more digits (ITU-T E.164 caps the total at 15 digits).
CREATE OR REPLACE FUNCTION intake.is_e164(p_phone text)
RETURNS boolean
LANGUAGE sql
IMMUTABLE
PARALLEL SAFE
SET search_path = pg_catalog, pg_temp
AS $$
  SELECT p_phone ~ '^\+[1-9][0-9]{7,14}$';
$$;

-- Best-effort normalisation to E.164. Strips the punctuation humans type
-- (spaces, dashes, dots, parentheses) and maps a leading '00' international
-- prefix to '+'. Deliberately does NOT guess a country code: a number without
-- one cannot be made canonical and is rejected by the caller.
CREATE OR REPLACE FUNCTION intake.normalize_phone(p_phone text)
RETURNS text
LANGUAGE plpgsql
IMMUTABLE
PARALLEL SAFE
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
  v_phone text;
BEGIN
  IF p_phone IS NULL THEN
    RETURN NULL;
  END IF;

  v_phone := btrim(p_phone);
  v_phone := regexp_replace(v_phone, '[\s().\-‐-―]', '', 'g');

  IF v_phone ~ '^00[1-9]' THEN
    v_phone := '+' || substring(v_phone from 3);
  END IF;

  IF NOT intake.is_e164(v_phone) THEN
    RETURN NULL;
  END IF;

  RETURN v_phone;
END;
$$;

CREATE OR REPLACE FUNCTION intake.touch_updated_at()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN
  NEW.updated_at := clock_timestamp();
  RETURN NEW;
END;
$$;

-- ---------------------------------------------------------------------------
-- questionnaire
-- ---------------------------------------------------------------------------

CREATE TABLE intake.questionnaire (
  id                      uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  slug                    text        NOT NULL UNIQUE
                                      CHECK (slug ~ '^[a-z0-9][a-z0-9-]{0,62}$'),
  title                   text        NOT NULL CHECK (btrim(title) <> ''),
  status                  text        NOT NULL DEFAULT 'draft'
                                      CHECK (status IN ('draft', 'published', 'archived')),
  -- How many answers a submission must carry. 8 today; a future questionnaire
  -- can ship a different number without a schema change.
  expected_question_count integer     NOT NULL CHECK (expected_question_count > 0),
  created_at              timestamptz NOT NULL DEFAULT clock_timestamp(),
  updated_at              timestamptz NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE intake.questionnaire IS
  'One intake questionnaire. Only status=published accepts submissions.';
COMMENT ON COLUMN intake.questionnaire.expected_question_count IS
  'Exact number of answers a submission must contain. Enforced by deferred constraint triggers and by the submit RPC.';

CREATE TRIGGER questionnaire_touch_updated_at
  BEFORE UPDATE ON intake.questionnaire
  FOR EACH ROW EXECUTE FUNCTION intake.touch_updated_at();

-- ---------------------------------------------------------------------------
-- question
-- ---------------------------------------------------------------------------

CREATE TABLE intake.question (
  id               uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  questionnaire_id uuid        NOT NULL REFERENCES intake.questionnaire (id) ON DELETE CASCADE,
  -- Stable client-facing handle. The submit RPC accepts codes, never raw ids.
  code             text        NOT NULL CHECK (code ~ '^[a-z0-9][a-z0-9_-]{0,62}$'),
  position         integer     NOT NULL CHECK (position > 0),
  prompt           text        NOT NULL CHECK (btrim(prompt) <> ''),
  help_text        text,
  answer_type      text        NOT NULL DEFAULT 'text'
                               CHECK (answer_type IN ('text', 'long_text', 'single_choice', 'multi_choice')),
  -- Choice payload for *_choice types; NULL for free text.
  options          jsonb       CHECK (options IS NULL OR jsonb_typeof(options) = 'array'),
  -- No is_required column on purpose: every defined question must be answered.
  -- A submission must carry exactly expected_question_count answers, so an
  -- optional question is not expressible today, and a column claiming otherwise
  -- would be a lie the RPC contradicts. Adding real optional-question support
  -- means reworking the count rule (e.g. expected = count of required
  -- questions, with optional answers permitted above it) -- a deliberate
  -- change, not a default.
  created_at       timestamptz NOT NULL DEFAULT clock_timestamp(),
  updated_at       timestamptz NOT NULL DEFAULT clock_timestamp(),

  UNIQUE (questionnaire_id, code),
  UNIQUE (questionnaire_id, position) DEFERRABLE INITIALLY IMMEDIATE,
  -- Referenced by intake.answer's composite FK: an answer can only point at a
  -- question that belongs to the same questionnaire as its submission.
  UNIQUE (questionnaire_id, id)
);

COMMENT ON TABLE intake.question IS
  'Ordered question definitions. Add rows to extend a questionnaire; copy is supplied by the content team.';

CREATE TRIGGER question_touch_updated_at
  BEFORE UPDATE ON intake.question
  FOR EACH ROW EXECUTE FUNCTION intake.touch_updated_at();

-- ---------------------------------------------------------------------------
-- submission
-- ---------------------------------------------------------------------------

CREATE TABLE intake.submission (
  id               uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  questionnaire_id uuid        NOT NULL REFERENCES intake.questionnaire (id) ON DELETE RESTRICT,
  -- Sensitive PII. Canonical E.164 only; never leaves the database via the API.
  phone_e164       text        NOT NULL CHECK (intake.is_e164(phone_e164)),
  created_at       timestamptz NOT NULL DEFAULT clock_timestamp(),

  -- One submission per phone number per questionnaire.
  UNIQUE (questionnaire_id, phone_e164),
  -- Referenced by intake.answer's composite FK.
  UNIQUE (id, questionnaire_id)
);

COMMENT ON TABLE intake.submission IS
  'One completed intake. Contains sensitive PII (phone_e164) and is never exposed through PostgREST.';
COMMENT ON COLUMN intake.submission.phone_e164 IS
  'Sensitive PII. Canonical E.164 (+<country><subscriber>). Never returned by the API.';

CREATE INDEX submission_questionnaire_created_at_idx
  ON intake.submission (questionnaire_id, created_at DESC);

-- ---------------------------------------------------------------------------
-- answer
-- ---------------------------------------------------------------------------

CREATE TABLE intake.answer (
  submission_id    uuid        NOT NULL,
  question_id      uuid        NOT NULL,
  -- Denormalised so the two composite FKs below can pin submission and
  -- question to the *same* questionnaire.
  questionnaire_id uuid        NOT NULL,
  value            text        NOT NULL CHECK (btrim(value) <> '' AND length(value) <= 4000),
  created_at       timestamptz NOT NULL DEFAULT clock_timestamp(),

  -- At most one answer per question per submission.
  PRIMARY KEY (submission_id, question_id),

  FOREIGN KEY (submission_id, questionnaire_id)
    REFERENCES intake.submission (id, questionnaire_id) ON DELETE CASCADE,
  FOREIGN KEY (questionnaire_id, question_id)
    REFERENCES intake.question (questionnaire_id, id) ON DELETE RESTRICT
);

COMMENT ON TABLE intake.answer IS
  'Answers for a submission. Composite FKs make it structurally impossible to answer a question from another questionnaire.';

CREATE INDEX answer_question_idx ON intake.answer (question_id);

-- ---------------------------------------------------------------------------
-- Deferred integrity: exactly expected_question_count answers per submission
-- ---------------------------------------------------------------------------

-- Checked at COMMIT so a submission and its 8 answers can be inserted in any
-- order inside one transaction, but no transaction can leave a submission with
-- the wrong number of answers -- including a direct write by service_role.
--
-- SECURITY DEFINER is required, not decorative: a deferred constraint trigger
-- fires at COMMIT, which is *after* public.submit_intake has returned and the
-- current user is plain `anon` again. Without it the trigger body cannot read
-- the intake schema and every anonymous submission fails at commit.
CREATE OR REPLACE FUNCTION intake.enforce_answer_count()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
  v_submission_id uuid;
  v_expected      integer;
  v_actual        integer;
BEGIN
  IF TG_TABLE_NAME = 'submission' THEN
    v_submission_id := NEW.id;
  ELSE
    v_submission_id := COALESCE(NEW.submission_id, OLD.submission_id);
  END IF;

  SELECT q.expected_question_count
    INTO v_expected
    FROM intake.submission s
    JOIN intake.questionnaire q ON q.id = s.questionnaire_id
   WHERE s.id = v_submission_id;

  -- Submission was removed in this transaction; nothing left to constrain.
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  SELECT count(*) INTO v_actual
    FROM intake.answer a
   WHERE a.submission_id = v_submission_id;

  IF v_actual <> v_expected THEN
    RAISE EXCEPTION
      'submission % has % answer(s); questionnaire requires exactly %',
      v_submission_id, v_actual, v_expected
      USING ERRCODE = 'integrity_constraint_violation';
  END IF;

  RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER submission_answer_count
  AFTER INSERT ON intake.submission
  DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW EXECUTE FUNCTION intake.enforce_answer_count();

CREATE CONSTRAINT TRIGGER answer_count
  AFTER INSERT OR UPDATE OR DELETE ON intake.answer
  DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW EXECUTE FUNCTION intake.enforce_answer_count();

-- ---------------------------------------------------------------------------
-- Deferred integrity: a published questionnaire defines exactly
-- expected_question_count questions
-- ---------------------------------------------------------------------------

-- SECURITY DEFINER for the same reason as intake.enforce_answer_count().
CREATE OR REPLACE FUNCTION intake.enforce_published_question_count()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
  v_questionnaire_id uuid;
  v_status           text;
  v_expected         integer;
  v_actual           integer;
BEGIN
  IF TG_TABLE_NAME = 'questionnaire' THEN
    v_questionnaire_id := NEW.id;
  ELSE
    v_questionnaire_id := COALESCE(NEW.questionnaire_id, OLD.questionnaire_id);
  END IF;

  SELECT q.status, q.expected_question_count
    INTO v_status, v_expected
    FROM intake.questionnaire q
   WHERE q.id = v_questionnaire_id;

  IF NOT FOUND OR v_status <> 'published' THEN
    RETURN NULL;
  END IF;

  SELECT count(*) INTO v_actual
    FROM intake.question qn
   WHERE qn.questionnaire_id = v_questionnaire_id;

  IF v_actual <> v_expected THEN
    RAISE EXCEPTION
      'questionnaire % is published with % question(s); expected exactly %',
      v_questionnaire_id, v_actual, v_expected
      USING ERRCODE = 'integrity_constraint_violation';
  END IF;

  RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER questionnaire_published_question_count
  AFTER INSERT OR UPDATE ON intake.questionnaire
  DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW EXECUTE FUNCTION intake.enforce_published_question_count();

CREATE CONSTRAINT TRIGGER question_published_question_count
  AFTER INSERT OR UPDATE OR DELETE ON intake.question
  DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW EXECUTE FUNCTION intake.enforce_published_question_count();

-- ---------------------------------------------------------------------------
-- Row level security
-- ---------------------------------------------------------------------------

-- Defence in depth. No policies exist, so RLS denies every row to every
-- non-owner role even if someone later hands out a stray table grant. The
-- table owner (and therefore the SECURITY DEFINER RPC) bypasses RLS.
ALTER TABLE intake.questionnaire ENABLE ROW LEVEL SECURITY;
ALTER TABLE intake.question      ENABLE ROW LEVEL SECURITY;
ALTER TABLE intake.submission    ENABLE ROW LEVEL SECURITY;
ALTER TABLE intake.answer        ENABLE ROW LEVEL SECURITY;

COMMIT;
