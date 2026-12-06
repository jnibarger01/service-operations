#!/usr/bin/env bash
# Proves the original invitation regression test actually detects the bug:
# it must FAIL with migrations through 004 and PASS with 005 applied.
set -euo pipefail
run="$(cd "$(dirname "$0")" && pwd)/run.sh"
out="$(mktemp)"; trap 'rm -f "$out"' EXIT
status=0; SO_DB_TEST_UNTIL=004 SO_DB_TEST_ONLY=00_invite_guard "$run" >"$out" 2>&1 || status=$?
cat "$out"
if [[ "$status" == 0 ]] || ! grep -q 'FAIL 1: non-member recorded an administrator invitation' "$out"; then
  echo "prove-005: FAILED - the invite-guard test did not catch the 004 bug (exit $status)"; exit 1
fi
echo "prove-005: 004 fails as expected (exit $status)"
SO_DB_TEST_UNTIL=005 SO_DB_TEST_ONLY=00_invite_guard "$run"
echo "prove-005: 005 passes; the test distinguishes the vulnerable and fixed guard"
