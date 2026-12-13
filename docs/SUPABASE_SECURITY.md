# Service Operations Supabase security audit

Audit date: 6 December 2026. Scope: every `SECURITY DEFINER` function, RLS policy, table and function grant, membership operation and privileged RPC in `migrations/002`–`004`, and the live `service-operations` project (`otnustnzapjqcmemcqhr`), inspected with read-only queries only.

## Findings

| ID | Severity | Where | Issue | Status |
|----|----------|-------|-------|--------|
| F1 | High | `so_invite_member` (004) | Guard `private.so_role(ws) <> 'administrator'`. `so_role` is NULL for a non-member, `NULL <> x` is NULL, and plpgsql `IF NULL` does not raise. Any signed-in user could invite themselves as administrator and claim it. | Fixed in 005 (`IS DISTINCT FROM`), kept in 006. |
| F2 | High | `so_claim_invitation` (002/003) | Invitations were never consumed, and the claim upserted the invited role. A revoked administrator regained membership on the next sign-in, and a demoted administrator was promoted back. | Fixed in 006: single-use invitations under a row lock. |
| F3 | Medium | `so_save_board` (002) | Payload check `jsonb_typeof(p->'ros') <> 'array'` is NULL when the key is missing, so a board without `ros` or `appointments` was saved. Any member could store a board the app cannot load. | Fixed in 006 (`IS DISTINCT FROM`). |
| F4 | Low | All three RPCs | No explicit identity check; NULL inputs surfaced as 23502, 40001 or 42501 instead of a clear rejection. Fail-closed, but by accident. | Fixed in 006: `authentication required` (42501) first, then NULL rejection (22023). |
| F5 | Low | `so_claim_invitation` | Sign-in required a pending invitation, so a member provisioned without one could not sign in. | Fixed in 006: existing members sign in from their membership. |
| F6 | Info | Project default privileges | The `public` schema grants anon and authenticated full rights on every new table, sequence and function. Each migration must revoke. | Guarded by catalog tests and a stub that emulates the defaults. Changing the defaults is a project-wide decision and was not made. |
| F7 | Info | Advisor 0029 | `so_claim_invitation`, `so_invite_member` and `so_save_board` are `SECURITY DEFINER` and callable by authenticated. | Accepted: they are the only write path and authorize inside. |
| F8 | Info | Advisor 0001 | Four unindexed foreign keys. | Fixed in 007. |
| F9 | Unverified | Auth settings | Claims trust `auth.users.email` of a confirmed user; that relies on secure email change being on. Sign-up may be open to anyone. | Check in the Supabase Auth settings. Not visible to SQL. |

Reviewed and sound: all five RLS policies are `SELECT`-only, scope by the row's own `workspace_id`, and fail closed on NULL; `private.so_role` returns only the caller's own role and is not exposed through the API; authenticated holds only `SELECT` on the five tables and anon holds nothing; realtime change events on `so_boards` pass through RLS.

## Test coverage

`db-test/tests/10_security.test.sql` (83 checks) covers identity, NULL input, verified claims, unauthorized claims, cross-workspace isolation, direct table access for members, administrators and anon, membership escalation, revoked and demoted administrators, and catalog invariants. `db-test/concurrency.sh` runs two simultaneous claims by one user. Against migration 005 the suite reports 21 failed checks and the concurrency check fails; against 006 and 007 all pass.

## Live project inspection

Read-only queries at 2026-12-06 23:00 UTC. Nothing was changed or deleted.

- Applied migrations: 002, 003 and 004 only. 005 is not applied, so the live project still has F1, F2 and F3.
- Function bodies match 002–004; `so_invite_member` still uses `<> 'administrator'`.
- Grants: anon has no table privilege and no `EXECUTE` on any `so_` function. Authenticated has `SELECT` on the five tables and `EXECUTE` on the three RPCs and `private.so_role`.
- RLS is enabled (not forced) on all five tables, with five `SELECT` policies.
- Data: 0 Auth users, 0 memberships, 0 audit rows, 1 workspace, 1 board at version 0, and 1 administrator invitation for the project owner's own address (checked by equality, not printed).
- Suspicious records: none.

## Security advisors

Run at 2026-12-06 23:01 UTC. Security: 0029 three times (F7, accepted). Performance: 0001 four times (F8, fixed by 007 once applied).

## Deployment plan

Status: not deployed. Needs the owner's approval.

1. Merge after both CI jobs pass (`static-and-browser`, `database-security`).
2. Snapshot, read-only: save `pg_get_functiondef` for the three RPCs and `private.so_role`; record counts of Auth users, memberships and invitations, and list administrator memberships. If anyone other than the owner has signed up, stop and review before continuing.
3. Apply in order as separate migrations: `005_invite_admin_guard`, `006_security_hardening`, `007_foreign_key_indexes`. Each is `CREATE OR REPLACE` or `CREATE INDEX IF NOT EXISTS`, and the tables are empty, so there is no lock or downtime concern.
4. Verify, read-only: `so_invite_member` contains `is distinct from 'administrator'`; `so_claim_invitation` contains `for update` and the invitation delete; grants are unchanged (anon none); `list_migrations` shows 005–007; advisors show 0029 three times and no 0001.
5. Negative check, writes rolled back (needs approval): in one transaction as `authenticated` with a random JWT subject, call `so_invite_member` and expect 42501, then roll back.
6. End to end: the owner signs up with the invited address, verifies and signs in (administrator); the invitation list is empty; a second sign-in still returns administrator; invite a test address; that user signs in as member and cannot invite.

Production security is verified only after steps 4–6 produce that evidence.

## Rollback plan

- 007: `rollback/007_foreign_key_indexes.down.sql` drops the four indexes.
- 006: `rollback/006_security_hardening.down.sql` returns the RPCs to their 005 state and re-creates invitations for current members so they can still sign in. It brings back F2–F5, so prefer a forward fix.
- 005: no rollback. The 004 guard must not be restored; fix forward.
- `npm run test:db:rollback` (also in CI) applies both rollback scripts on top of every migration and proves the 005 guard still holds.
