#!/usr/bin/env bash
# Database security regression runner.
#
# Applies the Supabase migrations to a brand-new throwaway database on a LOCAL
# Postgres server, with a minimal Supabase stand-in, and runs every test in
# db-test/tests plus the concurrency check. Each test gets its own database.
# It never connects to a hosted project and refuses anything that looks like one.
#
# Connection: PGHOST (unix socket path, localhost, 127.0.0.1 or ::1), PGPORT,
#   PGUSER (a superuser), PGPASSWORD. A disposable container reached under
#   another name must be named again in SO_DB_TEST_ALLOW_HOST.
# Options:
#   SO_DB_TEST_UNTIL=NNN   apply migrations up to and including number NNN
#   SO_DB_TEST_ONLY=text   run only tests whose file name contains text
#                          ("concurrency" selects the concurrency check)
#   SO_DB_TEST_LIST=1      print the migrations that would be applied and exit
#   SO_DB_TEST_EXTRA_SQL=a.sql:b.sql  apply these files after the migrations
#                          (used to exercise the rollback scripts)
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
refuse(){ echo "db-test: REFUSING: $*" >&2; exit 2; }

# ---- 1. Refuse production or hosted targets before any connection is made.
[[ -z "${DATABASE_URL:-}" ]] || refuse "DATABASE_URL is set; this runner only takes PGHOST/PGPORT for a local server"
[[ -z "${PGSERVICE:-}${PGSERVICEFILE:-}" ]] || refuse "PGSERVICE/PGSERVICEFILE are not accepted"
[[ -z "${PGHOSTADDR:-}" ]] || refuse "PGHOSTADDR is not accepted; use PGHOST"
host="${PGHOST:-}"
shopt -s nocasematch
case "$host" in
  *supabase.co*|*supabase.com*|*supabase.net*|*pooler*|*rds.amazonaws.com*|*neon.tech*)
    refuse "'$host' is a hosted database";;
esac
shopt -u nocasematch
case "$host" in
  ""|/*|localhost|127.0.0.1|::1) ;;
  *) [[ "${SO_DB_TEST_ALLOW_HOST:-}" == "$host" && "$host" != *,* ]] \
       || refuse "host '$host' is not local; set SO_DB_TEST_ALLOW_HOST=$host only for a disposable container";;
esac

# ---- 2. Discover migrations by numeric prefix; supports 010 and later.
# 001_workspace.sql is the older cloud-v11 schema; it is not part of the live
# project's history and conflicts with 002, so it is skipped on purpose.
skip_numbers=" 1 "
until_n=""
if [[ -n "${SO_DB_TEST_UNTIL:-}" ]]; then
  [[ "$SO_DB_TEST_UNTIL" =~ ^[0-9]+$ ]] || refuse "SO_DB_TEST_UNTIL must be a number"
  until_n=$((10#$SO_DB_TEST_UNTIL))
fi
declare -a candidates=() migrations=()
declare -A seen=()
for f in "$root"/migrations/*; do
  b="$(basename "$f")"
  [[ "$b" =~ ^([0-9]+)_[a-z0-9_]+\.sql$ ]] || refuse "unexpected file in migrations/: $b"
  n=$((10#${BASH_REMATCH[1]}))
  [[ -z "${seen[$n]:-}" ]] || refuse "duplicate migration number $n: $(basename "${seen[$n]}") and $b"
  seen[$n]="$f"
  candidates+=("$n"$'\t'"$f")
done
while IFS=$'\t' read -r n f; do
  [[ -n "$f" ]] || continue
  [[ "$skip_numbers" == *" $n "* ]] && continue
  [[ -n "$until_n" && "$n" -gt "$until_n" ]] && continue
  migrations+=("$f")
done < <(printf '%s\n' "${candidates[@]}" | sort -n -k1,1)
(( ${#migrations[@]} > 0 )) || refuse "no migrations selected"
echo "db-test: migrations: $(for f in "${migrations[@]}"; do basename "$f"; done | paste -sd' ')"
[[ "${SO_DB_TEST_LIST:-}" != 1 ]] || exit 0

psql_admin(){ psql -X -q -t -A -v ON_ERROR_STOP=1 -d postgres "$@"; }

# ---- 3. Refuse servers that are a Supabase instance or not under our control.
markers=$(psql_admin -c "select concat_ws(',',
  case when exists (select 1 from pg_roles where rolname in ('supabase_admin','supabase_auth_admin','authenticator')) then 'supabase-roles' end,
  case when exists (select 1 from pg_namespace where nspname in ('auth','supabase_migrations','storage')) then 'supabase-schemas' end,
  case when not (select rolsuper from pg_roles where rolname = current_user) then 'not-superuser' end)")
[[ -z "$markers" ]] || refuse "target server looks hosted or shared ($markers)"


# ---- 4. Throwaway databases, always dropped.
# fresh_db runs in a command-substitution subshell at both call sites, so an
# in-memory list would lose its appends; register names in a file instead.
created_registry="$(mktemp)"
cleanup(){
  [[ -f "$created_registry" ]] || return 0
  local d
  while IFS= read -r d; do
    [[ "$d" == so_dbtest_* ]] && psql_admin -c "drop database if exists \"$d\"" >/dev/null 2>&1 || true
  done < "$created_registry"
  rm -f "$created_registry"
}
trap cleanup EXIT
psql_admin -c "do \$\$ begin
  if not exists (select 1 from pg_roles where rolname='anon') then create role anon nologin; end if;
  if not exists (select 1 from pg_roles where rolname='authenticated') then create role authenticated nologin; end if;
end \$\$"

fresh_db(){
  local d="so_dbtest_$$_$1"
  psql_admin -c "create database \"$d\"" >/dev/null
  printf '%s\n' "$d" >> "$created_registry"
  psql -X -q -v ON_ERROR_STOP=1 -d "$d" -f "$root/db-test/supabase-stub.sql" >/dev/null
  for f in "${migrations[@]}"; do psql -X -q -v ON_ERROR_STOP=1 -d "$d" -f "$f" >/dev/null; done
  if [[ -n "${SO_DB_TEST_EXTRA_SQL:-}" ]]; then
    local extra; IFS=: read -r -a extra <<<"$SO_DB_TEST_EXTRA_SQL"
    for f in "${extra[@]}"; do psql -X -q -v ON_ERROR_STOP=1 -d "$d" -f "$f" >/dev/null; done
  fi
  psql -X -q -v ON_ERROR_STOP=1 -d "$d" -f "$root/db-test/helpers.sql" >/dev/null
  echo "$d"
}

failed=0; ran=0; i=0
log="$(mktemp)"; trap 'cleanup; rm -f "$log"' EXIT
for t in "$root"/db-test/tests/*.test.sql; do
  name="$(basename "$t")"
  [[ -z "${SO_DB_TEST_ONLY:-}" || "$name" == *"$SO_DB_TEST_ONLY"* ]] || continue
  i=$((i+1)); ran=$((ran+1)); db="$(fresh_db "$i")"
  echo "== $name"
  status=0; psql -X -q -v ON_ERROR_STOP=1 -d "$db" -f "$t" >"$log" 2>&1 || status=$?
  grep -E 'PASS|FAIL|ERROR|so_test:' "$log" | sed -E 's/^psql:[^ ]+ (NOTICE|WARNING|ERROR): +/  \1 /' || true
  (( status == 0 )) || { echo "!! $name failed (psql exit $status)"; failed=1; }
done
if [[ -z "${SO_DB_TEST_ONLY:-}" || "concurrency" == *"$SO_DB_TEST_ONLY"* ]]; then
  i=$((i+1)); ran=$((ran+1)); db="$(fresh_db "$i")"
  echo "== concurrency.sh"
  "$root/db-test/concurrency.sh" "$db" | sed 's/^/  /' || { echo "!! concurrency.sh failed"; failed=1; }
fi
(( ran > 0 )) || refuse "no tests matched SO_DB_TEST_ONLY='${SO_DB_TEST_ONLY:-}'"
if (( failed )); then echo "db-test: FAILED"; exit 1; fi
echo "db-test: all $ran database test files passed"
