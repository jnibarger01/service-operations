-- Run once in an approved Supabase project. Provision users in Auth first.
create table public.service_boards(id uuid primary key, payload jsonb not null default '{}', version bigint not null default 0);
create table public.service_members(board_id uuid references public.service_boards(id), user_id uuid references auth.users(id), role text not null check(role in ('advisor','dispatcher','manager')), primary key(board_id,user_id));
alter table public.service_boards enable row level security;
alter table public.service_members enable row level security;
revoke all on public.service_boards, public.service_members from anon, authenticated;
grant select on public.service_members, public.service_boards to authenticated;
grant update(payload,version) on public.service_boards to authenticated;
create policy own_membership on public.service_members for select to authenticated using(user_id=auth.uid());
create policy board_read on public.service_boards for select to authenticated using(exists(select 1 from public.service_members m where m.board_id=id and m.user_id=auth.uid()));
create policy board_write on public.service_boards for update to authenticated using(exists(select 1 from public.service_members m where m.board_id=id and m.user_id=auth.uid() and m.role in ('dispatcher','manager'))) with check(exists(select 1 from public.service_members m where m.board_id=id and m.user_id=auth.uid() and m.role in ('dispatcher','manager')));
-- As administrator: insert a board with a generated UUID and initial payload from a clean local export; insert memberships using actual Auth user UUIDs. Advisors are read-only in shared mode.
