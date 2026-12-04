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
