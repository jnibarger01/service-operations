-- Database security regression suite for the Service Operations shared board.
-- Each case runs as the role PostgREST would use (anon or authenticated) with a
-- simulated JWT subject. Failures are counted; so_test.finish() fails the run.
--
-- Fixtures
--   workspace A 11111111-..., workspace B 22222222-...
--   a1..01 administrator of A        a1..02 member of A
--   b2..01 administrator of B        c3..01 verified, never invited
--   c3..02 invited to A, unverified  c3..03 invited to A as member, verified
--   d4..01 invited to A as admin, later revoked
--   d4..02 invited to A as admin, later demoted
\set ON_ERROR_STOP on
set client_min_messages = notice;

insert into public.so_workspaces(id,name) values
  ('11111111-1111-1111-1111-111111111111','Workspace A'),
  ('22222222-2222-2222-2222-222222222222','Workspace B');
insert into public.so_boards(workspace_id,payload) values
  ('11111111-1111-1111-1111-111111111111','{"ros":[],"appointments":[]}'),
  ('22222222-2222-2222-2222-222222222222','{"ros":[{"id":"B-SECRET"}],"appointments":[]}');
insert into auth.users(id,email,email_confirmed_at) values
  ('a1000000-0000-0000-0000-000000000001','admin.a@example.com',now()),
  ('a1000000-0000-0000-0000-000000000002','member.a@example.com',now()),
  ('b2000000-0000-0000-0000-000000000001','admin.b@example.com',now()),
  ('c3000000-0000-0000-0000-000000000001','outsider@example.com',now()),
  ('c3000000-0000-0000-0000-000000000002','unverified@example.com',null),
  ('c3000000-0000-0000-0000-000000000003','invitee@example.com',now()),
  ('d4000000-0000-0000-0000-000000000001','revoked@example.com',now()),
  ('d4000000-0000-0000-0000-000000000002','demoted@example.com',now());
insert into public.so_memberships(workspace_id,user_id,role) values
  ('11111111-1111-1111-1111-111111111111','a1000000-0000-0000-0000-000000000001','administrator'),
  ('11111111-1111-1111-1111-111111111111','a1000000-0000-0000-0000-000000000002','member'),
  ('22222222-2222-2222-2222-222222222222','b2000000-0000-0000-0000-000000000001','administrator');
insert into public.so_invitations(workspace_id,email,role) values
  ('11111111-1111-1111-1111-111111111111','unverified@example.com','member'),
  ('11111111-1111-1111-1111-111111111111','invitee@example.com','member'),
  ('11111111-1111-1111-1111-111111111111','revoked@example.com','administrator'),
  ('11111111-1111-1111-1111-111111111111','demoted@example.com','administrator'),
  ('22222222-2222-2222-2222-222222222222','member.b@example.com','member');

------------------------------------------------------------------------------
-- 1. Explicit identity: a request with no JWT subject gets nothing.
select so_test.login(null);
select so_test.expect_error('no identity: claim rejected',
  $q$select public.so_claim_invitation('11111111-1111-1111-1111-111111111111')$q$, '42501');
select so_test.expect_error('no identity: save rejected',
  $q$select public.so_save_board('11111111-1111-1111-1111-111111111111',0,'{"ros":[],"appointments":[]}')$q$, '42501');
select so_test.expect_error('no identity: invite rejected',
  $q$select public.so_invite_member('11111111-1111-1111-1111-111111111111','x@example.com','member')$q$, '42501');
select so_test.expect_value('no identity: sees no boards',
  $q$select count(*)::text from public.so_boards$q$, '0');
select so_test.logout();

------------------------------------------------------------------------------
-- 2. NULL and malformed input is rejected explicitly, never silently passed.
select so_test.login('a1000000-0000-0000-0000-000000000001');
select so_test.expect_error('null input: invite with NULL workspace',
  $q$select public.so_invite_member(null,'x@example.com','member')$q$, '22023');
select so_test.expect_error('null input: invite with NULL email',
  $q$select public.so_invite_member('11111111-1111-1111-1111-111111111111',null,'member')$q$, '22023');
select so_test.expect_error('null input: invite with NULL role',
  $q$select public.so_invite_member('11111111-1111-1111-1111-111111111111','x@example.com',null)$q$, '22023');
select so_test.expect_error('invalid input: invite with unknown role',
  $q$select public.so_invite_member('11111111-1111-1111-1111-111111111111','x@example.com','owner')$q$, '22023');
select so_test.expect_error('invalid input: invite with malformed email',
  $q$select public.so_invite_member('11111111-1111-1111-1111-111111111111','not-an-email','member')$q$, '22023');
select so_test.expect_error('null input: claim with NULL workspace',
  $q$select public.so_claim_invitation(null)$q$, '22023');
select so_test.expect_error('null input: save with NULL workspace',
  $q$select public.so_save_board(null,0,'{"ros":[],"appointments":[]}')$q$, '22023');
select so_test.expect_error('null input: save with NULL expected version',
  $q$select public.so_save_board('11111111-1111-1111-1111-111111111111',null,'{"ros":[],"appointments":[]}')$q$, '22023');
select so_test.expect_error('null input: save with NULL payload',
  $q$select public.so_save_board('11111111-1111-1111-1111-111111111111',0,null)$q$, '22023');
select so_test.expect_error('invalid input: save payload missing ros',
  $q$select public.so_save_board('11111111-1111-1111-1111-111111111111',0,'{"appointments":[]}')$q$, '22023');
select so_test.expect_error('invalid input: save payload missing appointments',
  $q$select public.so_save_board('11111111-1111-1111-1111-111111111111',0,'{"ros":[]}')$q$, '22023');
select so_test.expect_error('invalid input: save payload ros not an array',
  $q$select public.so_save_board('11111111-1111-1111-1111-111111111111',0,'{"ros":{},"appointments":[]}')$q$, '22023');
select so_test.expect_value('invalid saves left the board untouched',
  $q$select version::text from public.so_boards where workspace_id='11111111-1111-1111-1111-111111111111'$q$, '0');
select so_test.logout();

------------------------------------------------------------------------------
-- 3. Verified invitation claim, then normal sign-in afterwards.
select so_test.login('c3000000-0000-0000-0000-000000000003');
select so_test.expect_value('verified invitee claims the invited role',
  $q$select public.so_claim_invitation('11111111-1111-1111-1111-111111111111')$q$, 'member');
select so_test.expect_value('claimed member can read their board',
  $q$select count(*)::text from public.so_boards where workspace_id='11111111-1111-1111-1111-111111111111'$q$, '1');
select so_test.expect_value('signing in again returns the same role',
  $q$select public.so_claim_invitation('11111111-1111-1111-1111-111111111111')$q$, 'member');
select so_test.logout();
select so_test.expect_value('claim consumes the invitation',
  $q$select count(*)::text from public.so_invitations where email='invitee@example.com'$q$, '0');
select so_test.expect_value('claim created exactly one membership',
  $q$select count(*)::text from public.so_memberships where user_id='c3000000-0000-0000-0000-000000000003'$q$, '1');

-- An existing member with no pending invitation can still sign in.
select so_test.login('a1000000-0000-0000-0000-000000000002');
select so_test.expect_value('existing member sign-in returns current role',
  $q$select public.so_claim_invitation('11111111-1111-1111-1111-111111111111')$q$, 'member');
select so_test.logout();

------------------------------------------------------------------------------
-- 4. Unauthorized claims.
select so_test.login('c3000000-0000-0000-0000-000000000001');
select so_test.expect_error('uninvited verified user cannot claim',
  $q$select public.so_claim_invitation('11111111-1111-1111-1111-111111111111')$q$, '42501');
select so_test.logout();
select so_test.login('c3000000-0000-0000-0000-000000000002');
select so_test.expect_error('invited but unverified user cannot claim',
  $q$select public.so_claim_invitation('11111111-1111-1111-1111-111111111111')$q$, '42501');
select so_test.logout();
select so_test.login('c3000000-0000-0000-0000-000000000003');
select so_test.expect_error('invitation to A cannot be claimed in B',
  $q$select public.so_claim_invitation('22222222-2222-2222-2222-222222222222')$q$, '42501');
select so_test.logout();
select so_test.expect_value('failed claims created no memberships',
  $q$select count(*)::text from public.so_memberships where user_id in
     ('c3000000-0000-0000-0000-000000000001','c3000000-0000-0000-0000-000000000002')
     or (user_id='c3000000-0000-0000-0000-000000000003' and workspace_id='22222222-2222-2222-2222-222222222222')$q$, '0');

------------------------------------------------------------------------------
-- 5. Cross-workspace isolation.
select so_test.login('a1000000-0000-0000-0000-000000000001');
select so_test.expect_value('admin A sees only board A',
  $q$select string_agg(workspace_id::text, ',') from public.so_boards$q$, '11111111-1111-1111-1111-111111111111');
select so_test.expect_value('admin A cannot read workspace B row',
  $q$select count(*)::text from public.so_workspaces where id='22222222-2222-2222-2222-222222222222'$q$, '0');
select so_test.expect_value('admin A sees no workspace B memberships',
  $q$select count(*)::text from public.so_memberships where workspace_id='22222222-2222-2222-2222-222222222222'$q$, '0');
select so_test.expect_value('admin A sees no workspace B invitations',
  $q$select count(*)::text from public.so_invitations where workspace_id='22222222-2222-2222-2222-222222222222'$q$, '0');
select so_test.expect_error('admin A cannot invite into B',
  $q$select public.so_invite_member('22222222-2222-2222-2222-222222222222','admin.a@example.com','administrator')$q$, '42501');
select so_test.expect_error('admin A cannot save board B',
  $q$select public.so_save_board('22222222-2222-2222-2222-222222222222',0,'{"ros":[],"appointments":[]}')$q$, '42501');
select so_test.logout();
select so_test.login('b2000000-0000-0000-0000-000000000001');
select so_test.expect_value('admin B sees only board B',
  $q$select string_agg(workspace_id::text, ',') from public.so_boards$q$, '22222222-2222-2222-2222-222222222222');
select so_test.expect_value('admin B sees no workspace A audit',
  $q$select count(*)::text from public.so_audit where workspace_id='11111111-1111-1111-1111-111111111111'$q$, '0');
select so_test.logout();
select so_test.expect_value('board B payload unchanged by A',
  $q$select payload->'ros'->0->>'id' from public.so_boards where workspace_id='22222222-2222-2222-2222-222222222222'$q$, 'B-SECRET');

------------------------------------------------------------------------------
-- 6. Direct table access is read-only under RLS; anon gets nothing.
select so_test.login('a1000000-0000-0000-0000-000000000002');
select so_test.expect_error('member cannot insert own admin membership',
  $q$insert into public.so_memberships(workspace_id,user_id,role) values ('22222222-2222-2222-2222-222222222222','a1000000-0000-0000-0000-000000000002','administrator')$q$, '42501');
select so_test.expect_error('member cannot update own role',
  $q$update public.so_memberships set role='administrator' where user_id='a1000000-0000-0000-0000-000000000002'$q$, '42501');
select so_test.expect_error('member cannot insert an invitation directly',
  $q$insert into public.so_invitations(workspace_id,email,role) values ('11111111-1111-1111-1111-111111111111','member.a@example.com','administrator')$q$, '42501');
select so_test.expect_error('member cannot write the board directly',
  $q$update public.so_boards set payload='{}'::jsonb$q$, '42501');
select so_test.expect_error('member cannot delete the board',
  $q$delete from public.so_boards$q$, '42501');
select so_test.expect_error('member cannot forge audit rows',
  $q$insert into public.so_audit(workspace_id,actor_id,prior_version,next_version) values ('11111111-1111-1111-1111-111111111111','a1000000-0000-0000-0000-000000000002',0,1)$q$, '42501');
select so_test.expect_error('member cannot create a workspace',
  $q$insert into public.so_workspaces(name) values ('Rogue')$q$, '42501');
select so_test.logout();
select so_test.login('a1000000-0000-0000-0000-000000000001');
select so_test.expect_error('admin cannot delete invitations directly',
  $q$delete from public.so_invitations$q$, '42501');
select so_test.expect_error('admin cannot delete memberships directly',
  $q$delete from public.so_memberships where user_id='a1000000-0000-0000-0000-000000000002'$q$, '42501');
select so_test.logout();
select so_test.login(null, 'anon');
select so_test.expect_error('anon cannot read boards',      $q$select count(*) from public.so_boards$q$, '42501');
select so_test.expect_error('anon cannot read invitations', $q$select count(*) from public.so_invitations$q$, '42501');
select so_test.expect_error('anon cannot read memberships', $q$select count(*) from public.so_memberships$q$, '42501');
select so_test.expect_error('anon cannot read audit',       $q$select count(*) from public.so_audit$q$, '42501');
select so_test.expect_error('anon cannot read workspaces',  $q$select count(*) from public.so_workspaces$q$, '42501');
select so_test.expect_error('anon cannot claim',
  $q$select public.so_claim_invitation('11111111-1111-1111-1111-111111111111')$q$, '42501');
select so_test.expect_error('anon cannot invite',
  $q$select public.so_invite_member('11111111-1111-1111-1111-111111111111','x@example.com','member')$q$, '42501');
select so_test.expect_error('anon cannot save',
  $q$select public.so_save_board('11111111-1111-1111-1111-111111111111',0,'{"ros":[],"appointments":[]}')$q$, '42501');
select so_test.logout();

------------------------------------------------------------------------------
-- 7. Membership escalation by a plain member.
select so_test.login('a1000000-0000-0000-0000-000000000002');
select so_test.expect_error('member cannot invite themselves as administrator',
  $q$select public.so_invite_member('11111111-1111-1111-1111-111111111111','member.a@example.com','administrator')$q$, '42501');
select so_test.expect_error('member cannot invite anyone',
  $q$select public.so_invite_member('11111111-1111-1111-1111-111111111111','friend@example.com','member')$q$, '42501');
select so_test.expect_value('member still a member after claim',
  $q$select public.so_claim_invitation('11111111-1111-1111-1111-111111111111')$q$, 'member');
select so_test.expect_value('member cannot read invitations',
  $q$select count(*)::text from public.so_invitations$q$, '0');
select so_test.expect_value('member cannot read audit',
  $q$select count(*)::text from public.so_audit$q$, '0');
select so_test.expect_value('member sees only their own membership row',
  $q$select count(*)::text from public.so_memberships$q$, '1');
select so_test.logout();

------------------------------------------------------------------------------
-- 8. Revoked administrator cannot come back through an old invitation.
select so_test.login('d4000000-0000-0000-0000-000000000001');
select so_test.expect_value('revoked-to-be admin first claims administrator',
  $q$select public.so_claim_invitation('11111111-1111-1111-1111-111111111111')$q$, 'administrator');
select so_test.logout();
delete from public.so_memberships where user_id='d4000000-0000-0000-0000-000000000001';  -- revocation by the project owner
select so_test.login('d4000000-0000-0000-0000-000000000001');
select so_test.expect_error('revoked admin cannot re-claim membership',
  $q$select public.so_claim_invitation('11111111-1111-1111-1111-111111111111')$q$, '42501');
select so_test.expect_value('revoked admin sees no board',
  $q$select count(*)::text from public.so_boards$q$, '0');
select so_test.expect_value('revoked admin sees no invitations',
  $q$select count(*)::text from public.so_invitations$q$, '0');
select so_test.expect_error('revoked admin cannot save',
  $q$select public.so_save_board('11111111-1111-1111-1111-111111111111',0,'{"ros":[],"appointments":[]}')$q$, '42501');
select so_test.expect_error('revoked admin cannot invite',
  $q$select public.so_invite_member('11111111-1111-1111-1111-111111111111','revoked@example.com','administrator')$q$, '42501');
select so_test.logout();
select so_test.expect_value('revoked admin has no membership after attempts',
  $q$select count(*)::text from public.so_memberships where user_id='d4000000-0000-0000-0000-000000000001'$q$, '0');

------------------------------------------------------------------------------
-- 9. Demoted administrator cannot re-escalate through an old invitation.
select so_test.login('d4000000-0000-0000-0000-000000000002');
select so_test.expect_value('demoted-to-be admin first claims administrator',
  $q$select public.so_claim_invitation('11111111-1111-1111-1111-111111111111')$q$, 'administrator');
select so_test.logout();
update public.so_memberships set role='member' where user_id='d4000000-0000-0000-0000-000000000002';  -- demotion by the project owner
select so_test.login('d4000000-0000-0000-0000-000000000002');
select so_test.expect_value('demoted admin stays member on sign-in',
  $q$select public.so_claim_invitation('11111111-1111-1111-1111-111111111111')$q$, 'member');
select so_test.expect_error('demoted admin cannot invite',
  $q$select public.so_invite_member('11111111-1111-1111-1111-111111111111','demoted@example.com','administrator')$q$, '42501');
select so_test.logout();

------------------------------------------------------------------------------
-- 10. A real administrator keeps working.
select so_test.login('a1000000-0000-0000-0000-000000000001');
select so_test.expect_ok('admin can invite a member',
  $q$select public.so_invite_member('11111111-1111-1111-1111-111111111111',' New.Tech@Example.com ','member')$q$);
select so_test.expect_value('admin invite is recorded and normalised',
  $q$select role from public.so_invitations where email='new.tech@example.com'$q$, 'member');
select so_test.expect_ok('admin can invite an administrator',
  $q$select public.so_invite_member('11111111-1111-1111-1111-111111111111','second.admin@example.com','administrator')$q$);
select so_test.expect_value('admin save advances the version',
  $q$select (public.so_save_board('11111111-1111-1111-1111-111111111111',0,'{"ros":[{"id":"RO-1"}],"appointments":[]}')).version::text$q$, '1');
select so_test.expect_error('stale save is a version conflict',
  $q$select public.so_save_board('11111111-1111-1111-1111-111111111111',0,'{"ros":[],"appointments":[]}')$q$, '40001');
select so_test.expect_value('save wrote one audit row attributed to the admin',
  $q$select count(*)::text from public.so_audit where actor_id='a1000000-0000-0000-0000-000000000001' and next_version=1$q$, '1');
select so_test.logout();
select so_test.login('a1000000-0000-0000-0000-000000000002');
select so_test.expect_value('member can save the board',
  $q$select (public.so_save_board('11111111-1111-1111-1111-111111111111',1,'{"ros":[],"appointments":[]}')).version::text$q$, '2');
select so_test.logout();

------------------------------------------------------------------------------
-- 11. Catalog invariants that keep future migrations honest.
select so_test.expect_value('every so_ SECURITY DEFINER function pins search_path',
  $q$select count(*)::text from pg_proc p join pg_namespace n on n.oid=p.pronamespace
     where n.nspname in ('public','private') and p.proname like 'so\_%' and p.prosecdef
       and not coalesce(p.proconfig @> array['search_path=""'], false)$q$, '0');
select so_test.expect_value('anon cannot execute any so_ function',
  $q$select count(*)::text from pg_proc p join pg_namespace n on n.oid=p.pronamespace
     where n.nspname in ('public','private') and p.proname like 'so\_%'
       and has_function_privilege('anon', p.oid, 'execute')$q$, '0');
select so_test.expect_value('PUBLIC cannot execute any so_ SECURITY DEFINER function',
  $q$select count(*)::text from pg_proc p join pg_namespace n on n.oid=p.pronamespace
     cross join lateral aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
     where n.nspname in ('public','private') and p.proname like 'so\_%' and p.prosecdef and a.grantee = 0$q$, '0');
select so_test.expect_value('anon holds no privilege on any so_ table',
  $q$select count(*)::text from information_schema.role_table_grants
     where table_schema='public' and table_name like 'so\_%' and grantee='anon'$q$, '0');
select so_test.expect_value('authenticated holds only SELECT on so_ tables',
  $q$select count(*)::text from information_schema.role_table_grants
     where table_schema='public' and table_name like 'so\_%' and grantee='authenticated' and privilege_type<>'SELECT'$q$, '0');
select so_test.expect_value('RLS is enabled on every so_ table',
  $q$select count(*)::text from pg_class c join pg_namespace n on n.oid=c.relnamespace
     where n.nspname='public' and c.relkind='r' and c.relname like 'so\_%' and not c.relrowsecurity$q$, '0');
select so_test.expect_value('no so_ table has a write policy',
  $q$select count(*)::text from pg_policies where schemaname='public' and tablename like 'so\_%' and cmd<>'SELECT'$q$, '0');

select so_test.finish();
