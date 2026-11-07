-- Auth.getUser verifies the account before this service-only RPC is invoked.
-- The FK validates existence without granting service_role SELECT on auth.users.
create or replace function public.reserve_practice_ai_call(p_user_id uuid)
returns boolean language plpgsql security invoker set search_path = '' as $$
declare today date := (now() at time zone 'UTC')::date;
  global_count integer; user_count integer;
begin
  if p_user_id is null then return false; end if;
  insert into public.practice_ai_global_usage(day) values(today) on conflict do nothing;
  select calls into global_count from public.practice_ai_global_usage where day=today for update;
  if global_count >= 50 then return false; end if;
  begin
    insert into public.practice_ai_user_usage(user_id,day) values(p_user_id,today) on conflict do nothing;
  exception when foreign_key_violation then
    return false;
  end;
  select calls into user_count from public.practice_ai_user_usage where user_id=p_user_id and day=today for update;
  if user_count >= 5 then return false; end if;
  update public.practice_ai_global_usage set calls=calls+1 where day=today;
  update public.practice_ai_user_usage set calls=calls+1 where user_id=p_user_id and day=today;
  delete from public.practice_ai_user_usage where day < today-7;
  delete from public.practice_ai_global_usage where day < today-7;
  return true;
end;
$$;
revoke all on function public.reserve_practice_ai_call(uuid) from public, anon, authenticated;
grant execute on function public.reserve_practice_ai_call(uuid) to service_role;
