-- Dedicated Service Operations project. Run after inspecting the target schema.
create table public.so_workspaces (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(name) between 1 and 120),
  created_at timestamptz not null default now()
);

create table public.so_invitations (
  workspace_id uuid not null references public.so_workspaces(id) on delete cascade,
  email text not null check (email = lower(email) and length(email) between 3 and 320),
  role text not null check (role in ('administrator','member')),
  primary key (workspace_id, email)
);

create table public.so_memberships (
  workspace_id uuid not null references public.so_workspaces(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null check (role in ('administrator','member')),
  primary key (workspace_id,user_id)
);

create table public.so_boards (
  workspace_id uuid primary key references public.so_workspaces(id) on delete cascade,
  payload jsonb not null default '{}'::jsonb,
  version bigint not null default 0 check (version >= 0),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id)
);

create table public.so_audit (
  id bigint generated always as identity primary key,
  workspace_id uuid not null references public.so_workspaces(id) on delete cascade,
  actor_id uuid not null references auth.users(id),
  prior_version bigint not null,
  next_version bigint not null,
  at timestamptz not null default now()
);

create schema if not exists private;
create or replace function private.so_role(p_workspace uuid) returns text
language sql stable security definer set search_path = '' as $$
  select role from public.so_memberships
  where workspace_id = p_workspace and user_id = (select auth.uid())
$$;
revoke all on function private.so_role(uuid) from public, anon;
grant usage on schema private to authenticated;
grant execute on function private.so_role(uuid) to authenticated;

alter table public.so_workspaces enable row level security;
alter table public.so_invitations enable row level security;
alter table public.so_memberships enable row level security;
alter table public.so_boards enable row level security;
alter table public.so_audit enable row level security;
revoke all on public.so_workspaces,public.so_invitations,public.so_memberships,public.so_boards,public.so_audit from anon,authenticated;
grant select on public.so_workspaces,public.so_memberships,public.so_boards,public.so_audit to authenticated;
create policy so_workspace_read on public.so_workspaces for select to authenticated
  using (private.so_role(id) is not null);
create policy so_member_read on public.so_memberships for select to authenticated
  using (user_id = (select auth.uid()) or private.so_role(workspace_id) = 'administrator');
create policy so_board_read on public.so_boards for select to authenticated
  using (private.so_role(workspace_id) is not null);
create policy so_audit_read on public.so_audit for select to authenticated
  using (private.so_role(workspace_id) = 'administrator');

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
revoke all on function public.so_claim_invitation(uuid) from public,anon;
grant execute on function public.so_claim_invitation(uuid) to authenticated;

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
revoke all on function public.so_save_board(uuid,bigint,jsonb) from public,anon;
grant execute on function public.so_save_board(uuid,bigint,jsonb) to authenticated;

-- Realtime notifications are hints. Client always reloads under RLS.
alter publication supabase_realtime add table public.so_boards;
