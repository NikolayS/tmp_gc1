-- 0003_seed_intake_questionnaire.sql
-- Seed the draft shell for the first intake questionnaire.
--
-- Deliberately no question rows: the copy for the 8 questions has not been
-- supplied yet, and inventing it would put placeholder text in front of real
-- visitors. The questionnaire stays in 'draft' -- submit_intake refuses drafts
-- and public.questionnaire_question hides them -- until the copy lands as
-- 8 intake.question rows and someone flips status to 'published'.
--
-- Idempotent: safe to re-run.

BEGIN;

INSERT INTO intake.questionnaire (slug, title, status, expected_question_count)
VALUES ('gamechangers-intake', 'Game Changers Intake', 'draft', 8)
ON CONFLICT (slug) DO NOTHING;

COMMIT;
