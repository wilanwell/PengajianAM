-- Server-only, atomic reservation before an external AI request. Failed requests
-- consume their reservation: no retries can bypass the daily ceiling.
create table public.practice_ai_global_usage (
  day date primary key,
  calls integer not null default 0 check (calls between 0 and 50)
);
create table public.practice_ai_user_usage (
  user_id uuid not null references auth.users(id) on delete cascade,
  day date not null,
  calls integer not null default 0 check (calls between 0 and 5),
  primary key (user_id, day)
);
alter table public.practice_ai_global_usage enable row level security;
alter table public.practice_ai_user_usage enable row level security;
revoke all on public.practice_ai_global_usage, public.practice_ai_user_usage from public, anon, authenticated;
grant select, insert, update, delete on public.practice_ai_global_usage, public.practice_ai_user_usage to service_role;

create function public.reserve_practice_ai_call(p_user_id uuid)
returns boolean language plpgsql security invoker set search_path = '' as $$
declare today date := (now() at time zone 'UTC')::date;
  global_count integer; user_count integer;
begin
  if p_user_id is null or not exists(select 1 from auth.users where id=p_user_id) then
    return false;
  end if;
  insert into public.practice_ai_global_usage(day) values(today) on conflict do nothing;
  -- Always acquire global first; serialize reservations across workers.
  select calls into global_count from public.practice_ai_global_usage where day=today for update;
  if global_count >= 50 then return false; end if;
  insert into public.practice_ai_user_usage(user_id,day) values(p_user_id,today) on conflict do nothing;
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
