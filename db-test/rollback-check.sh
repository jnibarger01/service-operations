#!/usr/bin/env bash
# The rollback scripts must never bring back the 004 self-invite: after
# applying them on top of every migration, the original invitation test passes.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
SO_DB_TEST_EXTRA_SQL="$root/rollback/007_foreign_key_indexes.down.sql:$root/rollback/006_security_hardening.down.sql" \
SO_DB_TEST_ONLY=00_invite_guard "$root/db-test/run.sh"
echo "rollback-check: rollback keeps the 005 invitation guard"
