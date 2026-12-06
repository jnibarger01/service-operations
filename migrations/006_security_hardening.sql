-- Security hardening for the shared board RPCs. Keeps the 005 invitation
-- guard (IS DISTINCT FROM 'administrator') and adds:
--   * an explicit authenticated-identity check in every privileged RPC;
--   * explicit NULL / malformed input rejection (22023) before any work;
--   * NULL-safe board payload validation: in 002 a payload without "ros" or
--     "appointments" made the check evaluate to NULL, so it was saved;
--   * single-use invitations: a claim consumes its invitation, so a revoked
--     or demoted administrator cannot sign in again and regain the old role
--     from an invitation row that was never removed;
--   * sign-in for existing members no longer depends on a lingering invitation.
-- Every function keeps SECURITY DEFINER, an empty search_path, and EXECUTE for
-- authenticated only. Signatures are unchanged, so the client needs no change.

create or replace function public.so_invite_member(p_workspace uuid,p_email text,p_role text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if (select auth.uid()) is null then
    raise exception 'authentication required' using errcode='42501';
  end if;
  if p_workspace is null or p_email is null or p_role is null then
    raise exception 'invalid invitation' using errcode='22023';
  end if;
  -- 005 guard, unchanged: a NULL role (non-member) is not an administrator.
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
declare v_uid uuid := (select auth.uid()); v_email text; v_role text;
begin
  if v_uid is null then raise exception 'authentication required' using errcode='42501'; end if;
  if p_workspace is null then raise exception 'workspace required' using errcode='22023'; end if;
  select lower(email) into v_email from auth.users
    where id=v_uid and email_confirmed_at is not null;
  if v_email is null then raise exception 'verified email required' using errcode='42501'; end if;

  -- A pending invitation is applied once and removed. The row lock serialises
  -- concurrent sign-ins by the same user; the loser sees the membership below.
  select role into v_role from public.so_invitations
    where workspace_id=p_workspace and email=v_email
    for update;
  if found then
    insert into public.so_memberships(workspace_id,user_id,role)
      values(p_workspace,v_uid,v_role)
      on conflict (workspace_id,user_id) do update set role=excluded.role;
    delete from public.so_invitations where workspace_id=p_workspace and email=v_email;
    return v_role;
  end if;

  -- No pending invitation: ordinary sign-in for an existing member.
  select role into v_role from public.so_memberships
    where workspace_id=p_workspace and user_id=v_uid;
  if v_role is null then raise exception 'invitation required' using errcode='42501'; end if;
  return v_role;
end $$;

create or replace function public.so_save_board(p_workspace uuid,p_expected_version bigint,p_payload jsonb)
returns public.so_boards language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := (select auth.uid()); v_row public.so_boards;
begin
  if v_uid is null then raise exception 'authentication required' using errcode='42501'; end if;
  if p_workspace is null or p_expected_version is null then
    raise exception 'invalid board' using errcode='22023';
  end if;
  if private.so_role(p_workspace) is null then raise exception 'membership required' using errcode='42501'; end if;
  -- IS DISTINCT FROM keeps a missing key from turning the whole check NULL.
  if p_payload is null
     or jsonb_typeof(p_payload) is distinct from 'object'
     or jsonb_typeof(p_payload->'ros') is distinct from 'array'
     or jsonb_typeof(p_payload->'appointments') is distinct from 'array'
     or pg_catalog.octet_length(p_payload::text) > 1048576 then
    raise exception 'invalid board' using errcode='22023';
  end if;
  update public.so_boards set payload=p_payload,version=version+1,
    updated_at=pg_catalog.now(),updated_by=v_uid
    where workspace_id=p_workspace and version=p_expected_version
    returning * into v_row;
  if not found then raise exception 'version conflict' using errcode='40001'; end if;
  insert into public.so_audit(workspace_id,actor_id,prior_version,next_version)
    values(p_workspace,v_uid,p_expected_version,v_row.version);
  return v_row;
end $$;

-- Re-assert grants. CREATE OR REPLACE keeps existing ACLs, but stating them
-- here makes the migration correct on its own and fails closed on a fresh
-- project, where Supabase default privileges would otherwise grant anon.
revoke all on function public.so_invite_member(uuid,text,text) from public,anon;
revoke all on function public.so_claim_invitation(uuid) from public,anon;
revoke all on function public.so_save_board(uuid,bigint,jsonb) from public,anon;
revoke all on function private.so_role(uuid) from public,anon;
grant execute on function public.so_invite_member(uuid,text,text) to authenticated;
grant execute on function public.so_claim_invitation(uuid) to authenticated;
grant execute on function public.so_save_board(uuid,bigint,jsonb) to authenticated;
grant execute on function private.so_role(uuid) to authenticated;
