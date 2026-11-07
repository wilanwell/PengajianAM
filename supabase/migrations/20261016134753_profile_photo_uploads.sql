-- Profile photos stay private; only owners and signed-in leaderboard viewers may read.
alter table public.profiles add column photo_path text;
alter table public.profiles add constraint profiles_photo_path_format
  check (photo_path is null or photo_path ~ '^[a-f0-9]{32}\.(jpg|png|webp)$');

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('profile-photos', 'profile-photos', false, 5242880,
  array['image/jpeg','image/png','image/webp']);

create index profiles_leaderboard_photo_path_idx on public.profiles (photo_path)
  where leaderboard_opt_in = true and photo_path is not null;

-- This private helper is necessary to check opt-in without exposing profile rows.
create or replace function private.can_read_leaderboard_photo(p_path text)
returns boolean language sql stable security definer set search_path = ''
as $$
  select auth.uid() is not null and exists (
    select 1 from public.profiles p
    where p.photo_path = p_path and p.leaderboard_opt_in = true
  );
$$;
revoke all on function private.can_read_leaderboard_photo(text) from public, anon;
grant execute on function private.can_read_leaderboard_photo(text) to authenticated;

create policy profile_photos_read on storage.objects for select to authenticated
using (bucket_id = 'profile-photos' and (owner_id = (select auth.uid())::text
  or private.can_read_leaderboard_photo(name)));

-- Each replacement uses a new unpredictable object name; overwrites are not allowed.
create policy profile_photos_insert on storage.objects for insert to authenticated
with check (bucket_id = 'profile-photos' and owner_id = (select auth.uid())::text
  and name ~ '^[a-f0-9]{32}\.(jpg|png|webp)$');

-- Protect active photos even if a save timed out after the server committed it.
create policy profile_photos_delete_unused on storage.objects for delete to authenticated
using (bucket_id = 'profile-photos' and owner_id = (select auth.uid())::text
  and not exists (select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.photo_path = objects.name));

create or replace function private.validate_profile_photo_owner()
returns trigger language plpgsql security invoker set search_path = ''
as $$
begin
  if new.photo_path is not null and
     (tg_op = 'INSERT' or new.photo_path is distinct from old.photo_path) then
    if not exists (select 1 from storage.objects o
      where o.bucket_id = 'profile-photos' and o.name = new.photo_path
        and o.owner_id = new.id::text) then
      raise exception using errcode = '23514', message = 'Profile photo must belong to this user.';
    end if;
  end if;
  return new;
end;
$$;
revoke all on function private.validate_profile_photo_owner() from public, anon, authenticated;
create trigger validate_profile_photo_owner before insert or update of photo_path
on public.profiles for each row execute function private.validate_profile_photo_owner();

create or replace function
public.get_leaderboard_v2(
  p_period text,
  p_limit integer default 100
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid;

  v_current_display_name text;
  v_is_participating boolean;
  v_current_user_xp integer;

  v_server_time timestamptz;
  v_local_time timestamp without time zone;

  v_local_period_start
    timestamp without time zone;

  v_local_period_end
    timestamp without time zone;

  v_period_start timestamptz;
  v_period_end timestamptz;

  v_participant_count integer;
  v_entries jsonb;
begin
  v_user_id := auth.uid();

  if v_user_id is null then
    raise exception using
      errcode = '42501',
      message =
        'Authentication required.';
  end if;

  if p_period is null
     or p_period not in (
       'weekly',
       'monthly'
     ) then
    raise exception using
      errcode = '22023',
      message =
        'period must be weekly '
        'or monthly.';
  end if;

  if p_limit is null
     or p_limit < 3
     or p_limit > 100 then
    raise exception using
      errcode = '22023',
      message =
        'limit must be between '
        '3 and 100.';
  end if;

  select
    profile.display_name,
    profile.leaderboard_opt_in
  into
    v_current_display_name,
    v_is_participating
  from public.profiles as profile
  where profile.id = v_user_id;

  if not found then
    raise exception using
      errcode = '22023',
      message =
        'User profile was not found.';
  end if;

  v_server_time := clock_timestamp();

  v_local_time :=
    v_server_time
      at time zone
      'Asia/Kuala_Lumpur';

  if p_period = 'weekly' then
    v_local_period_start :=
      date_trunc(
        'week',
        v_local_time
      );

    v_local_period_end :=
      v_local_period_start +
      interval '1 week';

  else
    v_local_period_start :=
      date_trunc(
        'month',
        v_local_time
      );

    v_local_period_end :=
      v_local_period_start +
      interval '1 month';
  end if;

  v_period_start :=
    v_local_period_start
      at time zone
      'Asia/Kuala_Lumpur';

  v_period_end :=
    v_local_period_end
      at time zone
      'Asia/Kuala_Lumpur';

  select
    coalesce(
      sum(
        attempt.earned_xp
      ),
      0
    )::integer
  into
    v_current_user_xp
  from public.quiz_attempts
    as attempt
  where attempt.user_id =
          v_user_id
    and attempt.completed_at >=
          v_period_start
    and attempt.completed_at <
          v_period_end;

  /*
   * Semua pengguna yang memilih opt-in
   * dianggap peserta, termasuk pengguna
   * yang masih mempunyai 0 XP.
   */
  select count(*)::integer
  into v_participant_count
  from public.profiles as profile
  where profile.leaderboard_opt_in =
          true;

  with participant_xp as (
    select
      profile.id as user_id,

      profile.display_name,
      profile.avatar_id,
      profile.photo_path,

      coalesce(
        sum(
          attempt.earned_xp
        ),
        0
      )::integer as xp,

      md5(
        profile.id::text
        || ':'
        || p_period
        || ':'
        || v_period_start::text
      ) as period_entry_id

    from public.profiles as profile

    left join public.quiz_attempts
      as attempt
      on attempt.user_id =
           profile.id
     and attempt.completed_at >=
           v_period_start
     and attempt.completed_at <
           v_period_end

    where profile.leaderboard_opt_in =
            true

    group by
      profile.id,
      profile.display_name
  ),

  ranked_entries as (
    select
      participant.user_id,

      participant.display_name,
      participant.avatar_id,
      participant.photo_path,

      participant.xp,

      participant.period_entry_id,

      row_number() over (
        order by
          participant.xp desc,
          participant.period_entry_id asc
      )::integer as rank,

      participant.user_id =
        v_user_id as is_current_user

    from participant_xp as participant
  ),

  selected_entries as (
    select
      ranked.user_id,
      ranked.display_name,
      ranked.avatar_id,
      ranked.photo_path,
      ranked.xp,
      ranked.period_entry_id,
      ranked.rank,
      ranked.is_current_user

    from ranked_entries as ranked

    where ranked.rank <= p_limit
       or ranked.is_current_user = true
  )

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'entryId',
        selected.period_entry_id,

        'nickname',
        case
          when selected.is_current_user then
            selected.display_name

          else
            'Pelajar-'
            ||
            upper(
              substr(
                selected.period_entry_id,
                1,
                4
              )
            )
        end,

        'photoPath',
        selected.photo_path,

        'avatarId',
        selected.avatar_id,

        'rank',
        selected.rank,

        'xp',
        selected.xp,

        'previousRank',
        null,

        'isCurrentUser',
        selected.is_current_user
      )
      order by selected.rank
    ),
    '[]'::jsonb
  )
  into v_entries
  from selected_entries as selected;

  return jsonb_build_object(
    'period',
    p_period,

    'periodStartsAt',
    v_period_start,

    'periodEndsAt',
    v_period_end,

    'timezone',
    'Asia/Kuala_Lumpur',

    'generatedAt',
    v_server_time,

    'isParticipating',
    v_is_participating,

    'currentUserXp',
    v_current_user_xp,

    'participantCount',
    v_participant_count,

    'entries',
    v_entries
  );
end;
$$;

revoke execute on function public.get_leaderboard_v2(text, integer) from public, anon;
grant execute on function public.get_leaderboard_v2(text, integer) to authenticated;
