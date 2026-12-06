-- Regression tests: only a workspace administrator may record invitations.
-- Runs as the authenticated role with a simulated JWT subject, exactly how
-- PostgREST calls the RPC for a signed-in browser.
\set ON_ERROR_STOP on
\set ws      '''11111111-1111-1111-1111-111111111111'''
\set admin   '''aaaaaaaa-0000-0000-0000-000000000001'''
\set member  '''aaaaaaaa-0000-0000-0000-000000000002'''
\set outsider '''aaaaaaaa-0000-0000-0000-000000000003'''

insert into public.so_workspaces(id,name) values (:ws::uuid,'Test board');
insert into public.so_boards(workspace_id) values (:ws::uuid);
insert into auth.users(id,email,email_confirmed_at) values
  (:admin::uuid,'admin@example.com',now()),
  (:member::uuid,'member@example.com',now()),
  (:outsider::uuid,'outsider@example.com',now());
insert into public.so_memberships(workspace_id,user_id,role) values
  (:ws::uuid,:admin::uuid,'administrator'),
  (:ws::uuid,:member::uuid,'member');

-- 1. Signed-in user with no membership cannot invite themselves as administrator.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub', :outsider, true);
do $$ begin
  perform public.so_invite_member('11111111-1111-1111-1111-111111111111','outsider@example.com','administrator');
  raise exception 'FAIL 1: non-member recorded an administrator invitation';
exception when insufficient_privilege then
  raise notice 'PASS 1: non-member self-invite as administrator rejected';
end $$;
rollback;

-- 2. End to end: a non-member cannot turn the invite into an admin membership.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub', :outsider, true);
do $$ declare v_role text; begin
  begin
    perform public.so_invite_member('11111111-1111-1111-1111-111111111111','outsider@example.com','administrator');
  exception when insufficient_privilege then null;
  end;
  begin
    v_role := public.so_claim_invitation('11111111-1111-1111-1111-111111111111');
    raise exception 'FAIL 2: non-member claimed role % after self-invite', v_role;
  exception when insufficient_privilege then
    raise notice 'PASS 2: non-member has no invitation to claim';
  end;
end $$;
rollback;

-- 3. A plain member cannot invite (escalate) anyone.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub', :member, true);
do $$ begin
  perform public.so_invite_member('11111111-1111-1111-1111-111111111111','member@example.com','administrator');
  raise exception 'FAIL 3: member recorded an administrator invitation';
exception when insufficient_privilege then
  raise notice 'PASS 3: member invite rejected';
end $$;
rollback;

-- 4. No JWT subject at all is rejected.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub', '', true);
do $$ begin
  perform public.so_invite_member('11111111-1111-1111-1111-111111111111','nobody@example.com','member');
  raise exception 'FAIL 4: call without a user recorded an invitation';
exception when insufficient_privilege then
  raise notice 'PASS 4: call without a user rejected';
end $$;
rollback;

-- 5. A real administrator can still invite members and administrators.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub', :admin, true);
select public.so_invite_member(:ws::uuid,' New.Admin@Example.com ','administrator');
select public.so_invite_member(:ws::uuid,'tech@example.com','member');
do $$ begin
  if (select count(*) from public.so_invitations
      where workspace_id='11111111-1111-1111-1111-111111111111'
        and ((email='new.admin@example.com' and role='administrator') or
             (email='tech@example.com' and role='member'))) <> 2 then
    raise exception 'FAIL 5: administrator invitations were not recorded';
  end if;
  raise notice 'PASS 5: administrator can invite members and administrators';
end $$;
rollback;

-- 6. Anonymous role still has no execute grant.
do $$ begin
  if has_function_privilege('anon','public.so_invite_member(uuid,text,text)','execute') then
    raise exception 'FAIL 6: anon can execute so_invite_member';
  end if;
  raise notice 'PASS 6: anon cannot execute so_invite_member';
end $$;
