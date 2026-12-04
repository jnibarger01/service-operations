-- Apply only to a disposable local or explicitly authorized Supabase project.
-- Invite-only membership is provisioned by an administrator after Auth enrollment.
create table if not exists public.so_workspaces (
  id uuid primary key default gen_random_uuid(), name text not null check (length(name) between 1 and 120),
  created_at timestamptz not null default now()
);
create table if not exists public.so_memberships (
  workspace_id uuid not null references public.so_workspaces(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null check (role in ('administrator','manager','dispatcher','advisor','technician','parts')),
  primary key (workspace_id,user_id)
);
create table if not exists public.so_repair_orders (
  id uuid primary key default gen_random_uuid(), workspace_id uuid not null references public.so_workspaces(id),
  external_id text, payload jsonb not null default '{}'::jsonb,
  version bigint not null default 0 check (version >= 0),
  updated_at timestamptz not null default now(), updated_by uuid references auth.users(id),
  unique (workspace_id,id), unique (workspace_id,external_id)
);
create table if not exists public.so_assignments (
  id uuid primary key default gen_random_uuid(), workspace_id uuid not null references public.so_workspaces(id),
  repair_order_id uuid not null, technician_id uuid not null, bay_id text not null,
  starts_at timestamptz not null, ends_at timestamptz not null,
  check (ends_at > starts_at),
  foreign key (workspace_id,repair_order_id) references public.so_repair_orders(workspace_id,id)
);
create table if not exists public.so_audit (
  id bigint generated always as identity primary key,
  workspace_id uuid not null references public.so_workspaces(id),
  actor_id uuid not null references auth.users(id),
  entity text not null, entity_id uuid not null,
  prior_version bigint, next_version bigint,
  action text not null, at timestamptz not null default now()
);
create index if not exists so_ro_workspace_idx on public.so_repair_orders(workspace_id,updated_at);
create index if not exists so_audit_workspace_idx on public.so_audit(workspace_id,at);
create extension if not exists btree_gist;
alter table public.so_assignments add constraint so_no_bay_overlap exclude using gist
  (workspace_id with =, bay_id with =, tstzrange(starts_at,ends_at,'[)') with &&);
alter table public.so_assignments add constraint so_no_technician_overlap exclude using gist
  (workspace_id with =, technician_id with =, tstzrange(starts_at,ends_at,'[)') with &&);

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
alter table public.so_memberships enable row level security;
alter table public.so_repair_orders enable row level security;
alter table public.so_assignments enable row level security;
alter table public.so_audit enable row level security;
revoke all on public.so_workspaces,public.so_memberships,public.so_repair_orders,public.so_assignments,public.so_audit from anon,authenticated;
grant select on public.so_workspaces,public.so_memberships,public.so_repair_orders,public.so_assignments,public.so_audit to authenticated;
create policy so_workspace_read on public.so_workspaces for select to authenticated
  using (private.so_role(id) is not null);
create policy so_membership_read on public.so_memberships for select to authenticated
  using (user_id = (select auth.uid()) or private.so_role(workspace_id) in ('administrator','manager'));
create policy so_ro_read on public.so_repair_orders for select to authenticated
  using (private.so_role(workspace_id) is not null);
create policy so_assignment_read on public.so_assignments for select to authenticated
  using (private.so_role(workspace_id) is not null);
create policy so_audit_read on public.so_audit for select to authenticated
  using (private.so_role(workspace_id) in ('administrator','manager'));

-- All writes go through narrow RPCs. Direct table mutation is unavailable to authenticated users.
create or replace function public.so_update_ro(p_workspace uuid,p_id uuid,p_expected_version bigint,p_payload jsonb)
returns public.so_repair_orders language plpgsql security definer set search_path = '' as $$
declare v_row public.so_repair_orders;
begin
  if private.so_role(p_workspace) not in ('administrator','manager','dispatcher') then
    raise exception 'not authorized' using errcode = '42501';
  end if;
  if p_payload is null or jsonb_typeof(p_payload) <> 'object' or pg_catalog.octet_length(p_payload::text) > 1048576 then
    raise exception 'invalid payload' using errcode = '22023';
  end if;
  update public.so_repair_orders set payload = p_payload, version = version + 1,
    updated_at = pg_catalog.now(), updated_by = (select auth.uid())
  where workspace_id = p_workspace and id = p_id and version = p_expected_version
  returning * into v_row;
  if not found then raise exception 'version conflict or missing record' using errcode = '40001'; end if;
  insert into public.so_audit(workspace_id,actor_id,entity,entity_id,prior_version,next_version,action)
  values(p_workspace,(select auth.uid()),'repair_order',p_id,p_expected_version,v_row.version,'update');
  return v_row;
end $$;
revoke all on function public.so_update_ro(uuid,uuid,bigint,jsonb) from public,anon;
grant execute on function public.so_update_ro(uuid,uuid,bigint,jsonb) to authenticated;

-- Administrator provisions workspaces/memberships and initial records via a trusted console.
-- The application must never contain a service-role key.
