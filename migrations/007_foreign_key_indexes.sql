-- Supabase performance advisor (unindexed_foreign_keys). so_memberships(user_id)
-- also backs auth.users deletes and per-user membership lookups.
create index if not exists so_memberships_user_id_idx on public.so_memberships(user_id);
create index if not exists so_audit_workspace_at_idx on public.so_audit(workspace_id, at);
create index if not exists so_audit_actor_id_idx on public.so_audit(actor_id);
create index if not exists so_boards_updated_by_idx on public.so_boards(updated_by);
