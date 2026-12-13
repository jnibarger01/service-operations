#!/usr/bin/env bash
# Self-test for db-test/run.sh: production refusals and migration discovery.
# The host checks make no connection. The server-marker check needs the local
# test server (PGHOST/PGPORT/PGUSER) and creates then drops a role named
# supabase_admin on it.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
fail=0
expect(){ # label expected_exit command...
  local label="$1" want="$2"; shift 2
  local out status=0; out="$("$@" 2>&1)" || status=$?
  if [[ "$status" == "$want" ]]; then echo "PASS: $label"; else echo "FAIL: $label (exit $status, wanted $want): $out"; fail=1; fi
}
run="$root/db-test/run.sh"
expect "refuses a Supabase host"            2 env PGHOST=db.abcdefgh.supabase.co "$run"
expect "refuses a Supabase pooler host"     2 env PGHOST=aws-0-us-east-2.pooler.supabase.com "$run"
expect "refuses a remote IP"                2 env PGHOST=10.1.2.3 "$run"
expect "refuses an allow-listed hosted host" 2 env PGHOST=db.x.supabase.co SO_DB_TEST_ALLOW_HOST=db.x.supabase.co "$run"
expect "refuses DATABASE_URL"               2 env DATABASE_URL=postgres://u@db.x.supabase.co/postgres "$run"
expect "refuses PGHOSTADDR"                 2 env PGHOSTADDR=10.1.2.3 "$run"
expect "refuses PGSERVICE"                  2 env PGSERVICE=prod "$run"

# Migration discovery: numeric order across 3-digit and longer prefixes.
tmp="$(mktemp -d)"; trap 'find "$tmp" -mindepth 1 -delete; rmdir "$tmp"' EXIT
mkdir -p "$tmp/db-test" "$tmp/migrations"
cp "$run" "$tmp/db-test/run.sh"
for m in 001_legacy 002_base 009_nine 010_ten 011_eleven 100_hundred; do : >"$tmp/migrations/$m.sql"; done
list(){ env SO_DB_TEST_LIST=1 "$@" "$tmp/db-test/run.sh" 2>&1 | sed -n 's/^db-test: migrations: //p'; }
got="$(list)"; want="002_base.sql 009_nine.sql 010_ten.sql 011_eleven.sql 100_hundred.sql"
[[ "$got" == "$want" ]] && echo "PASS: discovers 010 and later in numeric order" || { echo "FAIL: discovery order: '$got'"; fail=1; }
got="$(list SO_DB_TEST_UNTIL=010)"; want="002_base.sql 009_nine.sql 010_ten.sql"
[[ "$got" == "$want" ]] && echo "PASS: SO_DB_TEST_UNTIL stops at 010" || { echo "FAIL: until: '$got'"; fail=1; }
: >"$tmp/migrations/10_dup.sql"
expect "refuses duplicate migration numbers" 2 env SO_DB_TEST_LIST=1 "$tmp/db-test/run.sh"
rm "$tmp/migrations/10_dup.sql"; : >"$tmp/migrations/README.txt"
expect "refuses unexpected files in migrations/" 2 env SO_DB_TEST_LIST=1 "$tmp/db-test/run.sh"
rm "$tmp/migrations/README.txt"

# Server markers: a cluster that has Supabase roles is refused even on localhost.
if psql -X -q -t -A -d postgres -c "select 1" >/dev/null 2>&1; then
  psql -X -q -d postgres -c "create role supabase_admin nologin" >/dev/null
  expect "refuses a server with Supabase roles" 2 "$run"
  psql -X -q -d postgres -c "drop role supabase_admin" >/dev/null
else
  echo "FAIL: no local server for the marker check"; fail=1
fi
(( fail == 0 )) && echo "runner-guard: all checks passed" || { echo "runner-guard: FAILED"; exit 1; }
