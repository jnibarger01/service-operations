-- Rollback for 007. Indexes only; no data or permission change.
drop index if exists public.so_memberships_user_id_idx;
drop index if exists public.so_audit_workspace_at_idx;
drop index if exists public.so_audit_actor_id_idx;
drop index if exists public.so_boards_updated_by_idx;
