# Optional authenticated workspace (V11 foundation)

The standalone application uses synthetic local data. It does not connect to Supabase or upload local records automatically. This migration is for a disposable local project or an explicitly approved project only.

1. Disable public signups and configure invitations in Supabase Auth.
2. Run `migrations/001_workspace.sql` in the SQL editor as an administrator. Do not commit project credentials.
3. Create a workspace and provision users in Auth, then insert membership rows with exact Auth user IDs. Initial repair orders require an administrator-controlled import; no public insert grant exists.
4. Supply only the project URL and publishable key to a browser client. Never use a service-role key in frontend code.
5. Integrate `cloud-v11.js` through an explicit authenticated workspace opt-in. `save` uses a versioned RPC. A `CONFLICT` or network failure retains the pending edit in memory and requires user review; it never silently overwrites server data. Pending edits must be exported or persisted securely by the host UI before a reload.
6. Enable `so_repair_orders` in the Realtime publication in the approved project if live subscriptions are desired. The client filters by workspace; RLS is the actual access boundary. Reconnect always reloads current records.

## Security model

All tables have RLS and no anonymous grants. Authenticated users can read only workspace records. Only administrator, manager, and dispatcher roles may call the whole-record update RPC. Other roles are currently read-only. Membership and initial record provisioning are administrator tasks; there is no public provisioning API. The update RPC checks role and expected version in one database transaction, then appends an audit entry. Assignment exclusion constraints prevent overlapping technician or bay reservations in the same workspace.

## Required live validation before operational use

This code has local unit tests only. In a disposable Supabase project, verify access as users from two workspaces; denied cross-tenant reads and writes; denied advisor/technician/parts writes; concurrent version conflicts; RLS on Realtime; audit insertion; overlapping assignment rejection; reconnect behavior; and rollback of the migration. Do not use dealership records until those tests pass and the organization approves the workspace.

Documentation reference: [Supabase RLS guide](https://supabase.com/docs/guides/database/postgres/row-level-security) and [Postgres changes guide](https://supabase.com/docs/guides/realtime/postgres-changes).
