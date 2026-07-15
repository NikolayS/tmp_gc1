# Intake database

PostgreSQL schema behind the Game Changers intake flow: an anonymous visitor
answers **exactly 8 questions** and leaves a phone number.

The phone number is the sensitive part of this design. It is required, stored
only in canonical E.164, and **never leaves the database through the API** — a
successful submission returns nothing but an opaque `uuid`.

## Layout

```
db/
  migrations/
    0001_intake_core.sql              # schema, tables, constraints, RLS
    0002_intake_api.sql               # public view + submit RPC + grants
    0003_seed_intake_questionnaire.sql# draft questionnaire shell (no copy yet)
  tests/
    01_intake_test.sql                # schema + RPC behaviour (no roles needed)
    02_intake_roles_test.sql          # anon/authenticated/service_role privileges
  postgrest.conf.example
  .env.example
```

Migrations are versioned and applied in filename order, once each. `0003` is the
only one written to be re-runnable.

## Applying

```bash
psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f db/migrations/0001_intake_core.sql
psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f db/migrations/0002_intake_api.sql
psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f db/migrations/0003_seed_intake_questionnaire.sql
```

`0002` grants to `anon`, `authenticated` and `service_role` **only if the cluster
has them**. On a stock PostgreSQL it logs `role ... not present, skipping grants`
and succeeds, so the same migrations run on vanilla PostgreSQL and on a
PostgREST/Supabase cluster.

Only `pgcrypto` is required, for `gen_random_uuid()`.

## Testing

```bash
npm run db:test                       # fresh postgres:17-alpine via Docker
DATABASE_URL=postgres://... npm run db:test   # or an existing server
```

The runner exercises both shapes of cluster, in this order (roles are
cluster-wide, so vanilla has to go first):

1. **vanilla** — no PostgREST roles. Proves the migrations apply to stock
   PostgreSQL. `02_intake_roles_test.sql` detects the missing roles and skips.
2. **postgrest** — `anon`, `authenticated`, `service_role` created first. Proves
   the grants and the privilege boundary.

Both test files are plain `psql -v ON_ERROR_STOP=1 -f` scripts against a fresh
migrated database. They print nothing when they pass, clean up after themselves,
and abort the run on the first failed assertion.

## Model

| Table | Holds |
| --- | --- |
| `intake.questionnaire` | one questionnaire; `expected_question_count` says how many answers a submission must carry (8 today) |
| `intake.question` | ordered question definitions; add rows to extend a questionnaire |
| `intake.submission` | one intake, including `phone_e164` (**PII**) |
| `intake.answer` | the answers for a submission |

Questions are not hard-coded. A questionnaire declares how many answers it
expects, and its questions are rows — a future questionnaire can ask a different
number of questions without a schema change.

### Why a submission cannot be malformed

These hold against *any* writer, including a superuser doing manual inserts, not
just against the RPC:

- **Exactly N answers** — deferred constraint triggers on `submission` and
  `answer` re-check the count at `COMMIT`, against the questionnaire's
  `expected_question_count`.
- **No duplicate answers** — `answer` is keyed `(submission_id, question_id)`.
- **No foreign or invented question ids** — `answer` carries `questionnaire_id`
  and composite FKs pin it to both `submission (id, questionnaire_id)` and
  `question (questionnaire_id, id)`. An answer to another questionnaire's
  question is structurally impossible, not merely validated against.
- **One submission per phone per questionnaire** — `UNIQUE (questionnaire_id,
  phone_e164)`. The same phone may answer a *different* questionnaire.
- **E.164 only** — a `CHECK` on `phone_e164`, so even a direct insert cannot
  store a national-format number.
- **A published questionnaire has exactly `expected_question_count` questions** —
  deferred constraint triggers on `questionnaire` and `question`.

## API surface

PostgREST is pointed at `public`, which contains exactly two objects. The base
tables live in `intake`, and **no API role is granted `USAGE` on that schema** —
not even `service_role`.

### `GET /questionnaire_question`

Read-only question copy for published questionnaires. No PII. Drafts are hidden.

```bash
curl "$API_URL/questionnaire_question?questionnaire_slug=eq.gamechangers-intake&order=position"
```

### `POST /rpc/submit_intake`

The only write path. `SECURITY DEFINER`, `search_path` pinned to
`pg_catalog, pg_temp`, and not executable by `PUBLIC`.

```bash
curl -X POST "$API_URL/rpc/submit_intake" \
  -H 'Content-Type: application/json' \
  -d '{
        "questionnaire_slug": "gamechangers-intake",
        "phone": "+1 (415) 555-0123",
        "answers": [
          {"question_code": "q1", "value": "..."},
          {"question_code": "q2", "value": "..."}
        ]
      }'
```

Returns the submission id and nothing else:

```json
"3f8a1c2e-5b7d-4e91-a0c3-6d2f8b4e1a90"
```

The whole call is one transaction: if any check fails, no submission and no
answers exist. Errors never echo the phone number back — that text can end up in
proxy and application logs.

| Condition | SQLSTATE | PostgREST status |
| --- | --- | --- |
| unknown or unpublished questionnaire | `22023` | 400 |
| phone missing, malformed, or not E.164 | `22023` | 400 |
| not exactly `expected_question_count` answers | `22023` | 400 |
| duplicate, unknown, or foreign `question_code` | `22023` | 400 |
| blank answer, or one over 4000 chars | `22023` | 400 |
| phone already submitted this questionnaire | `23505` | 409 |

Phone input is normalised before validation: spaces, dashes, dots and
parentheses are stripped, and a leading `00` becomes `+`. A country code is
never guessed — `415-555-0123` is rejected rather than assumed to be American.

## Going live

The seeded `gamechangers-intake` questionnaire is a **draft shell with no
questions**, because the copy has not been supplied yet. `submit_intake` refuses
drafts and the public view hides them, so the endpoint is inert until:

1. the 8 questions are inserted as `intake.question` rows (`code`, `position`,
   `prompt`), and
2. `status` is flipped to `published`.

Step 2 fails unless exactly 8 questions exist, so the questionnaire cannot go
live half-written.

```sql
BEGIN;
INSERT INTO intake.question (questionnaire_id, code, position, prompt)
SELECT id, 'q1', 1, 'First question copy…'
  FROM intake.questionnaire WHERE slug = 'gamechangers-intake';
-- … q2 through q8 …
UPDATE intake.questionnaire SET status = 'published' WHERE slug = 'gamechangers-intake';
COMMIT;
```

## Reading submissions

There is deliberately no API for this. Phone numbers and answers are reachable
only with a direct database connection as the owner:

```sql
SELECT s.id, s.created_at, s.phone_e164, q.code, a.value
  FROM intake.submission s
  JOIN intake.answer a   ON a.submission_id = s.id
  JOIN intake.question q ON q.id = a.question_id
 ORDER BY s.created_at DESC, q.position;
```

Anything that later needs this over HTTP should get its own narrow, audited view
or RPC — not a grant on `intake`.

## Notes for whoever extends this

- Row level security is enabled on all four base tables with **no policies**, so
  a stray future `GRANT` still yields zero rows. The owner bypasses RLS, which
  is what lets the `SECURITY DEFINER` functions work.
- The constraint trigger functions are `SECURITY DEFINER` **by necessity**.
  Deferred triggers fire at `COMMIT`, after `submit_intake` has returned and the
  session is plain `anon` again; without it every anonymous submission fails at
  commit with `permission denied for schema intake`. There is a regression test.
- `submit_intake` takes `question_code`, never a raw `question.id`. Codes are
  stable, readable, and scoped to a questionnaire.
