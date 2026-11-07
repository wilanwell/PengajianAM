-- Run against lsgthdkglziuzitkmcyn after the quota migration, before activation.
-- All quota mutations are rolled back. No model call or learner data mutation.
begin;
do $$
begin
  if has_function_privilege('anon','public.reserve_practice_ai_call(uuid)','execute')
    or has_function_privilege('authenticated','public.reserve_practice_ai_call(uuid)','execute')
    or has_table_privilege('anon','public.practice_ai_user_usage','select')
    or has_table_privilege('authenticated','public.practice_ai_global_usage','update') then
    raise exception 'Unexpected client access to AI quotas';
  end if;
  if (select count(*) from pg_class where oid in ('public.practice_ai_global_usage'::regclass,'public.practice_ai_user_usage'::regclass) and relrowsecurity) <> 2 then
    raise exception 'RLS missing';
  end if;
  if exists(select 1 from public.practice_ai_global_usage) or exists(select 1 from public.practice_ai_user_usage) then
    raise exception 'Pre-activation test requires unused quotas';
  end if;
end $$;
set local role service_role;
do $$
declare target uuid := '38ece15c-19fb-4e2d-b738-b28b2a4b5039';
begin
  if public.reserve_practice_ai_call(null) then raise exception 'Null user accepted'; end if;
  for i in 1..5 loop
    if not public.reserve_practice_ai_call(target) then raise exception 'Expected reservation %', i; end if;
  end loop;
  if public.reserve_practice_ai_call(target) then raise exception 'User cap failed'; end if;
  if (select sum(calls) from public.practice_ai_global_usage) <> 5 then raise exception 'Counters mismatch'; end if;
  update public.practice_ai_global_usage set calls=50
    where day=(now() at time zone 'utc')::date;
  if public.reserve_practice_ai_call(target) then raise exception 'Global cap failed'; end if;
end $$;
rollback;
select 'quota_permissions_and_limits_passed' as verification,
 (select count(*) from public.practice_ai_global_usage) as global_rows_after_rollback,
 (select count(*) from public.practice_ai_user_usage) as user_rows_after_rollback;
