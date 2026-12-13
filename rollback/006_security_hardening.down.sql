-- Rollback for 006: returns the RPCs to their 005 state. It does NOT restore the
-- vulnerable 004 guard: so_invite_member keeps IS DISTINCT FROM 'administrator'.
-- Prefer a forward fix. Rolling back brings back two known weaknesses:
--   * invitations are no longer consumed, so a revoked or demoted administrator
--     can regain the role by signing in again while their invitation exists;
--   * a board payload missing "ros" or "appointments" passes validation.
-- The 005 claim requires a pending invitation for every sign-in, so this
-- script first re-creates an invitation for each current member whose
-- invitation 006 consumed; otherwise those members could not sign in.

insert into public.so_invitations(workspace_id,email,role)
  select m.workspace_id, lower(u.email), m.role
  from public.so_memberships m join auth.users u on u.id = m.user_id
  where u.email is not null
on conflict (workspace_id,email) do nothing;

create or replace function public.so_invite_member(p_workspace uuid,p_email text,p_role text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if private.so_role(p_workspace) is distinct from 'administrator' then
    raise exception 'administrator required' using errcode='42501';
  end if;
  p_email := lower(trim(p_email));
  if p_email !~ '^[^@ ]+@[^@ ]+\.[^@ ]+$' or length(p_email)>320 or
     p_role not in ('administrator','member') then
    raise exception 'invalid invitation' using errcode='22023';
  end if;
  insert into public.so_invitations(workspace_id,email,role)
    values(p_workspace,p_email,p_role)
    on conflict (workspace_id,email) do update set role=excluded.role;
end $$;

create or replace function public.so_claim_invitation(p_workspace uuid)
returns text language plpgsql security definer set search_path = '' as $$
declare v_email text; v_role text;
begin
  if (select auth.uid()) is null then raise exception 'authentication required' using errcode='42501'; end if;
  select lower(email) into v_email from auth.users
    where id=(select auth.uid()) and email_confirmed_at is not null;
  if v_email is null then raise exception 'verified email required' using errcode='42501'; end if;
  select role into v_role from public.so_invitations
    where workspace_id=p_workspace and email=v_email;
  if v_role is null then raise exception 'invitation required' using errcode='42501'; end if;
  insert into public.so_memberships(workspace_id,user_id,role)
    values(p_workspace,(select auth.uid()),v_role)
    on conflict (workspace_id,user_id) do update set role=excluded.role;
  return v_role;
end $$;

create or replace function public.so_save_board(p_workspace uuid,p_expected_version bigint,p_payload jsonb)
returns public.so_boards language plpgsql security definer set search_path = '' as $$
declare v_row public.so_boards;
begin
  if private.so_role(p_workspace) is null then raise exception 'membership required' using errcode='42501'; end if;
  if p_payload is null or jsonb_typeof(p_payload)<>'object' or
    jsonb_typeof(p_payload->'ros')<>'array' or
    jsonb_typeof(p_payload->'appointments')<>'array' or
    pg_catalog.octet_length(p_payload::text)>1048576 then
    raise exception 'invalid board' using errcode='22023';
  end if;
  update public.so_boards set payload=p_payload,version=version+1,
    updated_at=pg_catalog.now(),updated_by=(select auth.uid())
    where workspace_id=p_workspace and version=p_expected_version
    returning * into v_row;
  if not found then raise exception 'version conflict' using errcode='40001'; end if;
  insert into public.so_audit(workspace_id,actor_id,prior_version,next_version)
    values(p_workspace,(select auth.uid()),p_expected_version,v_row.version);
  return v_row;
end $$;

revoke all on function public.so_invite_member(uuid,text,text) from public,anon;
revoke all on function public.so_claim_invitation(uuid) from public,anon;
revoke all on function public.so_save_board(uuid,bigint,jsonb) from public,anon;
grant execute on function public.so_invite_member(uuid,text,text) to authenticated;
grant execute on function public.so_claim_invitation(uuid) to authenticated;
grant execute on function public.so_save_board(uuid,bigint,jsonb) to authenticated;
