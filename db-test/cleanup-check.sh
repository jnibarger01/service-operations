#!/usr/bin/env bash
# Regression check: run.sh must drop every throwaway database it creates.
# No Postgres needed: a stub psql on PATH records create/drop statements and
# run.sh executes against a hermetic copy of the db-test tree (dummy migration,
# dummy test, dummy concurrency check), which exercises both fresh_db call
# sites. Guards the subshell bug where fresh_db appended to an in-memory list
# from inside command substitution and the EXIT trap dropped nothing, leaking
# so_dbtest_* databases on the local server.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"; trap 'find "$tmp" -mindepth 1 -delete; rmdir "$tmp"' EXIT
mkdir -p "$tmp/db-test/tests" "$tmp/migrations" "$tmp/bin"
cp "$root/db-test/run.sh" "$root/db-test/supabase-stub.sql" "$root/db-test/helpers.sql" "$tmp/db-test/"
: >"$tmp/migrations/002_dummy.sql"
: >"$tmp/db-test/tests/00_dummy.test.sql"
printf '#!/usr/bin/env bash\nexit 0\n' >"$tmp/db-test/concurrency.sh"
cat >"$tmp/bin/psql" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$PSQL_STUB_LOG"
STUB
chmod +x "$tmp/db-test/concurrency.sh" "$tmp/bin/psql"
log="$tmp/psql.log"; : >"$log"
env -u PGHOST -u DATABASE_URL -u PGSERVICE -u PGSERVICEFILE -u PGHOSTADDR \
  -u SO_DB_TEST_ONLY -u SO_DB_TEST_UNTIL -u SO_DB_TEST_LIST -u SO_DB_TEST_EXTRA_SQL \
  PATH="$tmp/bin:$PATH" PSQL_STUB_LOG="$log" "$tmp/db-test/run.sh" >"$tmp/run.out" 2>&1 || {
  echo "FAIL: run.sh exited nonzero under stub psql:"; cat "$tmp/run.out"; exit 1; }
created="$(grep -o 'create database "so_dbtest_[^"]*"' "$log" | sed 's/.*"\(.*\)"/\1/' | sort -u || true)"
dropped="$(grep -o 'drop database if exists "so_dbtest_[^"]*"' "$log" | sed 's/.*"\(.*\)"/\1/' | sort -u || true)"
[[ -n "$created" ]] || { echo "FAIL: stub saw no create database; harness broken"; cat "$tmp/run.out"; exit 1; }
leaked="$(comm -23 <(printf '%s\n' "$created") <(printf '%s\n' "$dropped"))"
if [[ -n "$leaked" ]]; then
  echo "FAIL: throwaway databases created but never dropped:"
  printf '%s\n' "$leaked"
  exit 1
fi
echo "PASS: all $(printf '%s\n' "$created" | wc -l) throwaway databases dropped"
