-- Close the non-member administrator self-invite.
-- private.so_role() returns NULL for a caller with no membership, and
-- `NULL <> 'administrator'` is NULL, which plpgsql IF treats as false, so the
-- 004 guard let any signed-in user invite themselves as administrator and then
-- claim it with so_claim_invitation. IS DISTINCT FROM treats NULL as "not an
-- administrator" and fails closed.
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
revoke all on function public.so_invite_member(uuid,text,text) from public,anon;
grant execute on function public.so_invite_member(uuid,text,text) to authenticated;
