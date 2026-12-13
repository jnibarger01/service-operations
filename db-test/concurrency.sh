#!/usr/bin/env bash
# Two simultaneous sign-ins by the same invited user must yield one membership,
# both calls must succeed with the invited role, and the invitation is used once.
# Called by run.sh with the throwaway database name as $1.
set -euo pipefail
db="$1"
q(){ psql -X -q -t -A -v ON_ERROR_STOP=1 -d "$db" "$@"; }
q -c "insert into public.so_workspaces(id,name) values ('33333333-3333-3333-3333-333333333333','Race');
      insert into public.so_boards(workspace_id) values ('33333333-3333-3333-3333-333333333333');
      insert into auth.users(id,email,email_confirmed_at) values ('e5000000-0000-0000-0000-000000000001','racer@example.com',now());
      insert into public.so_invitations(workspace_id,email,role) values ('33333333-3333-3333-3333-333333333333','racer@example.com','member');"
claim="select so_test.login('e5000000-0000-0000-0000-000000000001');
       select public.so_claim_invitation('33333333-3333-3333-3333-333333333333');"
out1=$(mktemp); out2=$(mktemp); trap 'rm -f "$out1" "$out2"' EXIT
# Session 1 claims and keeps its transaction open so session 2 must contend with it.
( q -c "begin; $claim select pg_sleep(1.5); commit;" >"$out1" 2>&1 ) & p1=$!
sleep 0.3
( q -c "$claim" >"$out2" 2>&1 ) & p2=$!
s1=0; s2=0; wait "$p1" || s1=$?; wait "$p2" || s2=$?
fail=0
check(){ if [[ "$2" == "$3" ]]; then echo "PASS: $1"; else echo "FAIL: $1 (expected '$3', got '$2')"; fail=1; fi; }
check "concurrent claim 1 succeeded" "$s1:$(grep -x member "$out1" || true)" "0:member"
check "concurrent claim 2 succeeded" "$s2:$(grep -x member "$out2" || true)" "0:member"
check "concurrent claims produced one membership" \
  "$(q -c "select count(*) from public.so_memberships where user_id='e5000000-0000-0000-0000-000000000001'")" "1"
check "concurrent claims consumed the invitation" \
  "$(q -c "select count(*) from public.so_invitations where email='racer@example.com'")" "0"
if (( fail )); then echo "--- session 1"; cat "$out1"; echo "--- session 2"; cat "$out2"; exit 1; fi
