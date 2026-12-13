# Service Operations shared workspace

Project: `service-operations` in the `jnibarger01` Supabase organization. The static app holds only the project URL, publishable key, and workspace ID. Its dedicated schema uses `so_workspaces`, `so_invitations`, `so_memberships`, `so_boards`, and `so_audit`. RLS blocks anonymous reads and nonmembers. A verified, invited email can claim membership once: the claim creates the membership and removes the invitation, and later sign-ins use the membership. Every board write goes through `so_save_board` with a required version; concurrent writes fail with a conflict.

## First sign in

1. Open the published Service Operations site and choose **Connect team workspace** or Settings → Shared workspace.
2. Choose **Create invited account** with the invited email and a password entered only in the browser. Verify the email using the Supabase message.
3. Return to the site, choose **Sign in**, then **Open shared board**. The app warns before replacing any browser-local records.
4. Once signed in as administrator, add other invited emails in **Team invitations**. Each person must verify an account and sign in. The list shows pending invitations; an invitation leaves the list once its owner signs in.

The account session is memory-only. A page reload requires another sign in. The current board is cached in browser storage while in use. Sign out or reloading the page clears that cached board; sign in again to reload team data. Export any pending edits before a reload. Export a backup before discarding pending conflicts.

## Sync behavior

The app saves a complete versioned board containing repair orders, appointments, workforce, bays, loaners, and settings. The last local edit is retained while a save is in flight. Realtime signals trigger a fresh RLS-checked board read. A version conflict stops writes so another person's edits cannot be silently overwritten. **Reload latest** discards local pending edits after confirmation. **Publish local after review** retries against the newest version only after explicit confirmation.

The shared board is not a DMS feed, customer messaging service, or payroll system. The standalone role pages are workflow views, not permission boundaries. All invited members can write the board; administrators can add invitations. Do not use real dealership records until the organization approves this handling model and live user acceptance is complete.

## Verification

Browser tests exercise authentication and the save RPC using a mock client. The dedicated project has RLS enabled on all application tables; anonymous REST reads and writes return 401, and an authenticated role without membership sees zero boards. A real verified-user login, cross-device update, conflict, and recovery test still require the administrator to complete sign up.

Database security tests run against a throwaway database on a local Postgres (set `PGHOST`, `PGPORT`, `PGUSER`; the runner refuses hosted or production targets) with a minimal Supabase stand-in. They never touch the live project.

- `npm run test:db` applies every migration from 002 up and runs `db-test/tests/*.test.sql` and the concurrent-claim check.
- `npm run test:db:prove` shows the original invitation test failing on migration 004 and passing on 005.
- `npm run test:db:guard` checks the runner's production refusals and migration discovery.
- `npm run test:db:rollback` checks that the rollback scripts keep the 005 invitation guard.

The audit, live-project findings, and the deployment and rollback plan are in [SUPABASE_SECURITY.md](SUPABASE_SECURITY.md).
