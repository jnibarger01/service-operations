-- Assertion helpers for the database security suite. Loaded after the
-- migrations into the throwaway test database only.
create schema so_test;
grant usage on schema so_test to anon, authenticated;

-- Act as a signed-in user (or with p_user NULL, as a request with no JWT
-- subject) the way PostgREST does: switch role and set the claim.
create function so_test.login(p_user uuid, p_role text default 'authenticated')
returns void language plpgsql as $$
begin
  perform set_config('role', p_role, false);
  perform set_config('request.jwt.claim.sub', coalesce(p_user::text, ''), false);
end $$;

create function so_test.logout() returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', '', false);
  perform set_config('role', 'none', false);
end $$;

-- Failures are counted in a session setting, not raised, so one run reports
-- every failing case. so_test.finish() turns any failure into a nonzero exit.
create function so_test.fail(p_label text, p_detail text) returns void language plpgsql as $$
begin
  perform set_config('so_test.failures',
    (coalesce(nullif(current_setting('so_test.failures', true), ''), '0')::int + 1)::text, false);
  raise warning 'FAIL: % (%)', p_label, p_detail;
end $$;

create function so_test.expect_error(p_label text, p_sql text, p_sqlstate text)
returns void language plpgsql as $$
declare v_state text; v_msg text; v_ok boolean := false;
begin
  begin
    execute p_sql;
    v_ok := true;
  exception when others then
    get stacked diagnostics v_state = returned_sqlstate, v_msg = message_text;
  end;
  if v_ok then
    perform so_test.fail(p_label, 'expected SQLSTATE ' || p_sqlstate || ', statement succeeded');
  elsif v_state <> p_sqlstate then
    perform so_test.fail(p_label, 'expected SQLSTATE ' || p_sqlstate || ', got ' || v_state || ': ' || v_msg);
  else
    raise notice 'PASS: %', p_label;
  end if;
end $$;

create function so_test.expect_ok(p_label text, p_sql text)
returns void language plpgsql as $$
declare v_state text; v_msg text;
begin
  execute p_sql;
  raise notice 'PASS: %', p_label;
exception when others then
  get stacked diagnostics v_state = returned_sqlstate, v_msg = message_text;
  perform so_test.fail(p_label, 'expected success, got ' || v_state || ': ' || v_msg);
end $$;

-- Runs a query that returns one value and compares it as text.
create function so_test.expect_value(p_label text, p_sql text, p_expected text)
returns void language plpgsql as $$
declare v_actual text; v_state text; v_msg text;
begin
  begin
    execute p_sql into v_actual;
  exception when others then
    get stacked diagnostics v_state = returned_sqlstate, v_msg = message_text;
    perform so_test.fail(p_label, 'expected ' || coalesce(p_expected, 'NULL') || ', got error ' || v_state || ': ' || v_msg);
    return;
  end;
  if v_actual is distinct from p_expected then
    perform so_test.fail(p_label, 'expected ' || coalesce(p_expected, 'NULL') || ', got ' || coalesce(v_actual, 'NULL'));
  else
    raise notice 'PASS: %', p_label;
  end if;
end $$;

create function so_test.finish() returns void language plpgsql as $$
declare v_failures int := coalesce(nullif(current_setting('so_test.failures', true), ''), '0')::int;
begin
  if v_failures > 0 then
    raise exception 'so_test: % assertion(s) failed', v_failures;
  end if;
  raise notice 'so_test: all assertions passed';
end $$;

grant execute on all functions in schema so_test to anon, authenticated;
