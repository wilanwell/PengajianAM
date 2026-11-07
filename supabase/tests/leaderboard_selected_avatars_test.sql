-- All synthetic profiles and changes are rolled back.
begin;

insert into auth.users (id, email, raw_user_meta_data) values
  ('11111111-1111-4111-8111-111111111162', 'avatar-one-test@example.com', '{"display_name":"Avatar Test One"}'),
  ('22222222-2222-4222-8222-222222222262', 'avatar-two-test@example.com', '{"display_name":"Private Name Two"}'),
  ('33333333-3333-4333-8333-333333333362', 'avatar-out-test@example.com', '{"display_name":"Opted Out"}');

update public.profiles set leaderboard_opt_in = true, avatar_id = 'book',
  leaderboard_consent_at = now(), leaderboard_consent_version = '1.1'
where id = '11111111-1111-4111-8111-111111111162';
update public.profiles set leaderboard_opt_in = true, avatar_id = 'graduation',
  leaderboard_consent_at = now(), leaderboard_consent_version = '1.1'
where id = '22222222-2222-4222-8222-222222222262';
update public.profiles set leaderboard_opt_in = false, avatar_id = 'book'
where id = '33333333-3333-4333-8333-333333333362';

set local request.jwt.claim.sub = '11111111-1111-4111-8111-111111111162';
set local role authenticated;

do $$
declare
  period text;
  snapshot jsonb;
  own_entry jsonb;
  other_entry jsonb;
  other_id text;
begin
  -- Profiles stay private; only the safe leaderboard projection includes avatars.
  if exists (select 1 from public.profiles where id != auth.uid()) then
    raise exception 'Other profile rows must remain private';
  end if;
  foreach period in array array['weekly', 'monthly'] loop
    snapshot := public.get_leaderboard_v2(period, 100);
    select entry into own_entry from jsonb_array_elements(snapshot->'entries') entry
    where (entry->>'isCurrentUser')::boolean;
    other_id := md5('22222222-2222-4222-8222-222222222262:' || period || ':' ||
      (snapshot->>'periodStartsAt')::timestamptz::text);
    select entry into other_entry from jsonb_array_elements(snapshot->'entries') entry
    where entry->>'entryId' = other_id;
    if own_entry->>'avatarId' is distinct from 'book'
       or own_entry->>'nickname' is distinct from 'Avatar Test One'
       or other_entry->>'avatarId' is distinct from 'graduation'
       or other_entry->>'nickname' is distinct from 'Pelajar-' || upper(substr(other_id,1,4)) then
      raise exception 'Saved avatar or pseudonym mismatch for %', period;
    end if;
    if snapshot::text like '%Private Name Two%' or snapshot::text like '%Opted Out%'
       or snapshot::text like '%22222222-2222-4222-8222-222222222262%'
       or snapshot::text like '%avatar-two-test@example.com%' then
      raise exception 'Private participant data leaked';
    end if;
    if exists (select 1 from jsonb_array_elements(snapshot->'entries') entry where
       entry->>'entryId' = md5('33333333-3333-4333-8333-333333333362:' || period || ':' ||
         (snapshot->>'periodStartsAt')::timestamptz::text)) then
      raise exception 'Opted-out participant visible';
    end if;
  end loop;

  update public.profiles set avatar_id = 'graduation' where id = auth.uid();
  snapshot := public.get_leaderboard_v2('weekly', 100);
  select entry into own_entry from jsonb_array_elements(snapshot->'entries') entry
  where (entry->>'isCurrentUser')::boolean;
  if own_entry->>'avatarId' is distinct from 'graduation' then
    raise exception 'Changed avatar not reflected immediately';
  end if;

  update public.profiles set avatar_id = 'initials' where id = auth.uid();
  snapshot := public.get_leaderboard_v2('monthly', 100);
  select entry into own_entry from jsonb_array_elements(snapshot->'entries') entry
  where (entry->>'isCurrentUser')::boolean;
  if own_entry->>'avatarId' is distinct from 'initials' then
    raise exception 'Initials choice not preserved';
  end if;
  if has_function_privilege('anon', 'public.get_leaderboard_v2(text,integer)', 'execute') then
    raise exception 'Anonymous callers must not have leaderboard access';
  end if;
end;
$$;

reset role;
rollback;
select 'PASS: saved avatars, profile updates, weekly/monthly periods, private names, RLS and opt-out' as result;
