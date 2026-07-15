#!/usr/bin/env bash
#
# Apply db/migrations/*.sql to a throwaway PostgreSQL instance and run
# db/tests/*.sql against it.
#
#   scripts/db-test.sh                  # spin up a fresh container via Docker
#   DATABASE_URL=postgres://... scripts/db-test.sh
#                                       # use an existing server instead; the
#                                       # script creates and drops its own DBs
#
# Two scenarios run in sequence, and both must pass:
#
#   1. vanilla    -- no anon/authenticated/service_role roles in the cluster.
#                    Proves the migrations apply to a stock PostgreSQL.
#   2. postgrest  -- those roles exist. Proves the grants and the privilege
#                    boundary they describe.
#
# Roles are cluster-wide, so the vanilla scenario must run first.

set -euo pipefail

PG_IMAGE="${PG_IMAGE:-postgres:17-alpine}"
CONTAINER="gc-intake-test-$$"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MODE="docker"

if [[ -n "${DATABASE_URL:-}" ]]; then
  MODE="external"
fi

log()  { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
fail() { printf '\033[31mFAILED: %s\033[0m\n' "$*" >&2; exit 1; }

# --- plumbing ---------------------------------------------------------------

DB_VANILLA="gc_intake_vanilla"
DB_POSTGREST="gc_intake_postgrest"
CREATED_ROLES=()

# In docker mode the container takes everything with it. In external mode we are
# a guest on someone's cluster and must leave no databases and no roles behind --
# including on failure, which is why this is a trap.
cleanup() {
  local status=$?
  if [[ "$MODE" == "docker" ]]; then
    if docker inspect "$CONTAINER" >/dev/null 2>&1; then
      docker rm -f "$CONTAINER" >/dev/null 2>&1 || true
    fi
  else
    for db in "$DB_VANILLA" "$DB_POSTGREST"; do
      psql "$DATABASE_URL" -q -c "DROP DATABASE IF EXISTS $db WITH (FORCE)" >/dev/null 2>&1 || true
    done
    # Roles only after the databases that hold their grants are gone.
    for role in "${CREATED_ROLES[@]:-}"; do
      [[ -n "$role" ]] || continue
      psql "$DATABASE_URL" -q -c "DROP ROLE IF EXISTS $role" >/dev/null 2>&1 || true
    done
  fi
  exit $status
}
trap cleanup EXIT INT TERM

# psql against the maintenance database.
admin_sql() {
  if [[ "$MODE" == "docker" ]]; then
    docker exec -i "$CONTAINER" psql -v ON_ERROR_STOP=1 -U postgres -d postgres -q -c "$1"
  else
    psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -q -c "$1"
  fi
}

# DATABASE_URL with its database path swapped for $1. Passing `psql "$URL" -d db`
# instead would make psql read the URL as a *username*: the connection string is
# a positional argument, and -d has already claimed the dbname slot.
db_url() {
  local db="$1" base="$DATABASE_URL" query=""
  if [[ "$base" == *\?* ]]; then
    query="?${base#*\?}"
    base="${base%%\?*}"
  fi
  local scheme="${base%%://*}"
  local rest="${base#*://}"
  local authority="${rest%%/*}"          # [user[:pass]@]host[:port]
  printf '%s://%s/%s%s' "$scheme" "$authority" "$db" "$query"
}

# psql -f <repo-relative file> against one of the test databases.
run_file() {
  local db="$1" file="$2"
  if [[ "$MODE" == "docker" ]]; then
    docker exec -i "$CONTAINER" psql -v ON_ERROR_STOP=1 -U postgres -q -d "$db" -f "/work/$file"
  else
    psql "$(db_url "$db")" -v ON_ERROR_STOP=1 -q -f "$REPO_ROOT/$file"
  fi
}

# --- bring up a server ------------------------------------------------------

if [[ "$MODE" == "docker" ]]; then
  command -v docker >/dev/null 2>&1 || fail "docker not found (or set DATABASE_URL to use an existing server)"
  docker info >/dev/null 2>&1 || fail "the docker daemon is not reachable (or set DATABASE_URL)"

  log "Starting $PG_IMAGE as $CONTAINER"
  docker run -d --name "$CONTAINER" \
    -e POSTGRES_PASSWORD=postgres \
    -e POSTGRES_INITDB_ARGS="--data-checksums" \
    "$PG_IMAGE" >/dev/null

  # Probe over TCP, not the unix socket. The postgres image runs a temporary
  # socket-only server while it initialises the cluster; a socket probe goes
  # green against *that* one, and the real server is still down when the first
  # migration lands. The init server never listens on TCP.
  printf 'waiting for postgres'
  for _ in $(seq 1 90); do
    if docker exec "$CONTAINER" pg_isready -h 127.0.0.1 -U postgres -q >/dev/null 2>&1; then
      ready=1; break
    fi
    printf '.'; sleep 1
  done
  printf '\n'
  [[ "${ready:-}" == "1" ]] || fail "postgres did not become ready in 90s"

  docker exec "$CONTAINER" mkdir -p /work
  docker cp "$REPO_ROOT/db" "$CONTAINER:/work/" >/dev/null
else
  log "Using DATABASE_URL"
  psql "$DATABASE_URL" -q -c 'SELECT 1' >/dev/null 2>&1 || fail "cannot connect with DATABASE_URL"
fi

server_version="$(admin_sql 'SHOW server_version' | sed -n 3p | xargs)"
echo "server: PostgreSQL $server_version"

# --- scenario 1: vanilla PostgreSQL, no PostgREST roles ---------------------

log "Scenario 1/2: vanilla PostgreSQL (no anon/authenticated/service_role)"

for role in anon authenticated service_role; do
  if [[ "$(admin_sql "SELECT count(*) FROM pg_roles WHERE rolname = '$role'" | sed -n 3p | xargs)" != "0" ]]; then
    fail "role '$role' already exists; the vanilla scenario needs a cluster without it"
  fi
done

admin_sql "DROP DATABASE IF EXISTS $DB_VANILLA WITH (FORCE)"
admin_sql "CREATE DATABASE $DB_VANILLA"

for migration in "$REPO_ROOT"/db/migrations/*.sql; do
  echo "  applying $(basename "$migration")"
  run_file "$DB_VANILLA" "db/migrations/$(basename "$migration")"
done

run_file "$DB_VANILLA" "db/tests/01_intake_test.sql"
run_file "$DB_VANILLA" "db/tests/02_intake_roles_test.sql"

# 0001 and 0002 are versioned: a migration runner applies them once, so they are
# not expected to be re-runnable. The seed is, and says so.
log "Scenario 1/2: seed migration is re-runnable"
run_file "$DB_VANILLA" "db/migrations/0003_seed_intake_questionnaire.sql"
if [[ "$MODE" == "docker" ]]; then
  seed_rows="$(docker exec -i "$CONTAINER" psql -tAX -U postgres -d "$DB_VANILLA" \
    -c "SELECT count(*) FROM intake.questionnaire WHERE slug = 'gamechangers-intake'")"
else
  seed_rows="$(psql "$(db_url "$DB_VANILLA")" -tAX \
    -c "SELECT count(*) FROM intake.questionnaire WHERE slug = 'gamechangers-intake'")"
fi
[[ "$seed_rows" == "1" ]] || fail "re-running the seed produced $seed_rows questionnaire rows, expected 1"
echo "  seed re-applied cleanly (1 questionnaire row)"

# --- scenario 2: PostgREST-shaped cluster -----------------------------------

log "Scenario 2/2: PostgREST roles present"

for role in anon authenticated service_role; do
  CREATED_ROLES+=("$role")
done
admin_sql "CREATE ROLE anon NOLOGIN NOINHERIT"
admin_sql "CREATE ROLE authenticated NOLOGIN NOINHERIT"
admin_sql "CREATE ROLE service_role NOLOGIN NOINHERIT BYPASSRLS"

admin_sql "DROP DATABASE IF EXISTS $DB_POSTGREST WITH (FORCE)"
admin_sql "CREATE DATABASE $DB_POSTGREST"

for migration in "$REPO_ROOT"/db/migrations/*.sql; do
  echo "  applying $(basename "$migration")"
  run_file "$DB_POSTGREST" "db/migrations/$(basename "$migration")"
done

run_file "$DB_POSTGREST" "db/tests/01_intake_test.sql"
run_file "$DB_POSTGREST" "db/tests/02_intake_roles_test.sql"

log "All database tests passed"
