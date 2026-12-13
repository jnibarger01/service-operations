-- Minimal stand-in for the Supabase objects the migrations depend on, so they
-- can run against a plain local Postgres. Test use only; never apply to a project.
-- Roles are cluster-wide, so run.sh creates anon and authenticated before this file.
create schema auth;
create table auth.users (
  id uuid primary key,
  email text not null,
  email_confirmed_at timestamptz
);
-- Supabase resolves auth.uid() from the request JWT; tests set the claim directly.
create function auth.uid() returns uuid language sql stable as $$
  select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
$$;
grant usage on schema auth to anon, authenticated;
grant execute on function auth.uid() to anon, authenticated;
grant usage on schema public to anon, authenticated;
-- Supabase's default privileges hand every new public table, sequence and
-- function to anon and authenticated. Emulate them so a migration that forgets
-- to revoke is caught here instead of in production.
alter default privileges in schema public grant all on tables to anon, authenticated;
alter default privileges in schema public grant all on sequences to anon, authenticated;
alter default privileges in schema public grant execute on functions to anon, authenticated;
set client_min_messages = error;  -- local clusters warn that wal_level is not logical
create publication supabase_realtime;
reset client_min_messages;
