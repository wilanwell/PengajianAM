begin;
-- Only trusted project administrators may assign this role, never user metadata.
create table private.content_moderators (
  user_id uuid primary key references auth.users(id) on delete cascade
);
create table private.content_acceptances (
  user_id uuid primary key references auth.users(id) on delete cascade,
  version text not null check(version='1.0'),
  accepted_at timestamptz not null default clock_timestamp()
);
create table private.user_blocks (
  blocker_id uuid not null references auth.users(id) on delete cascade,
  blocked_id uuid not null references auth.users(id) on delete cascade,
  id uuid not null unique default gen_random_uuid(),
  label text not null,
  created_at timestamptz not null default clock_timestamp(),
  primary key(blocker_id,blocked_id), check(blocker_id<>blocked_id)
);
create index user_blocks_blocked_idx on private.user_blocks(blocked_id,blocker_id);
create table private.content_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid references auth.users(id) on delete set null,
  target_id uuid not null references auth.users(id) on delete cascade,
  photo_path text,
  reason text not null check(reason in ('sexual','violence','hate','impersonation','other')),
  details text not null default '' check(length(details)<=1000),
  status text not null default 'pending' check(status in ('pending','dismissed','actioned')),
  created_at timestamptz not null default clock_timestamp(),
  reviewed_at timestamptz,
  check(reporter_id is null or reporter_id<>target_id)
);
create index content_reports_queue_idx on private.content_reports(status,created_at);
create index content_reports_reporter_idx on private.content_reports(reporter_id,created_at);
create index content_reports_target_idx on private.content_reports(target_id);
create table private.hidden_profile_photos (
  name text primary key,
  user_id uuid not null references auth.users(id) on delete cascade
);
create index hidden_profile_photos_user_idx on private.hidden_profile_photos(user_id);
create table private.photo_restrictions (
  user_id uuid primary key references auth.users(id) on delete cascade
);
create table private.content_moderation_actions (
  id bigint generated always as identity primary key,
  report_id uuid not null references private.content_reports(id) on delete cascade,
  moderator_id uuid references auth.users(id) on delete set null,
  action text not null,
  note text not null check(length(note) between 3 and 1000),
  created_at timestamptz not null default clock_timestamp()
);
create index content_moderation_actions_report_idx on private.content_moderation_actions(report_id,created_at);
create index content_moderation_actions_moderator_idx on private.content_moderation_actions(moderator_id);
alter table private.content_moderators enable row level security;
alter table private.content_acceptances enable row level security;
alter table private.user_blocks enable row level security;
alter table private.content_reports enable row level security;
alter table private.hidden_profile_photos enable row level security;
alter table private.photo_restrictions enable row level security;
alter table private.content_moderation_actions enable row level security;
revoke all on private.content_moderators,private.content_acceptances,private.user_blocks,
  private.content_reports,private.hidden_profile_photos,private.photo_restrictions,
  private.content_moderation_actions from public,anon,authenticated;
revoke all on sequence private.content_moderation_actions_id_seq from public,anon,authenticated;

create function public.accept_profile_content_policy(p_version text)
returns void language plpgsql security definer set search_path='' as $$
begin
  if auth.uid() is null then raise insufficient_privilege using message='Authentication required.'; end if;
  if p_version is distinct from '1.0' then raise invalid_parameter_value using message='Unsupported content policy.'; end if;
  insert into private.content_acceptances(user_id,version) values(auth.uid(),p_version)
    on conflict(user_id) do update set version=excluded.version,accepted_at=clock_timestamp();
end;
$$;

-- A separate trigger keeps the existing allocation/cleanup lock protocol intact.
create function private.enforce_profile_content_policy()
returns trigger language plpgsql security definer set search_path='' as $$
declare v_user uuid;
begin
  if new.photo_path is null then return new; end if;
  v_user:=new.id;
  -- Lock the profile row, also used by moderation, to serialize activation/upload.
  perform 1 from public.profiles where id=v_user for update;
  if exists(select 1 from private.hidden_profile_photos where name=new.photo_path) then
    raise check_violation using message='This profile photo was removed by moderation.';
  end if;
  if exists(select 1 from private.photo_restrictions where user_id=v_user) then
    raise check_violation using message='Profile photo uploads are restricted. Contact support.';
  end if;
  return new;
end;
$$;
revoke all on function private.enforce_profile_content_policy() from public,anon,authenticated;
create or replace function private.can_allocate_profile_photo(p_user_id uuid)
returns boolean language sql security definer set search_path='' as $$
  select exists(select 1 from private.content_acceptances where user_id=p_user_id and version='1.0')
    and not exists(select 1 from private.photo_restrictions where user_id=p_user_id);
$$;
create trigger enforce_profile_content_policy before insert or update of photo_path on public.profiles
  for each row execute function private.enforce_profile_content_policy();

create function private.resolve_leaderboard_target(p_entry_id text,p_period text,p_start timestamptz)
returns uuid language plpgsql stable security definer set search_path='' as $$
declare v_start timestamptz; v_target uuid;
begin
  if auth.uid() is null then raise insufficient_privilege using message='Authentication required.'; end if;
  if p_period not in ('weekly','monthly') or p_period is null or p_start is null then
    raise invalid_parameter_value using message='Refresh leaderboard before continuing.';
  end if;
  v_start:=date_trunc(case when p_period='weekly' then 'week' else 'month' end,
    clock_timestamp() at time zone 'Asia/Kuala_Lumpur') at time zone 'Asia/Kuala_Lumpur';
  if p_start<>v_start and p_start<>(
    (v_start at time zone 'Asia/Kuala_Lumpur')-
    case when p_period='weekly' then interval '1 week' else interval '1 month' end
  ) at time zone 'Asia/Kuala_Lumpur' then
    raise invalid_parameter_value using message='Refresh leaderboard before continuing.';
  end if;
  select p.id into v_target from public.profiles p
    where md5(p.id::text||':'||p_period||':'||p_start::text)=p_entry_id
      and p.leaderboard_opt_in;
  if v_target is null or v_target=auth.uid() then
    raise invalid_parameter_value using message='Participant unavailable. Refresh leaderboard.';
  end if;
  return v_target;
end;
$$;
revoke all on function private.resolve_leaderboard_target(text,text,timestamptz) from public,anon,authenticated;

create function public.report_leaderboard_content(p_entry_id text,p_period text,p_start timestamptz,
  p_photo_path text,p_reason text,p_details text default '')
returns uuid language plpgsql security definer set search_path='' as $$
declare v_target uuid; v_id uuid;
begin
  v_target:=private.resolve_leaderboard_target(p_entry_id,p_period,p_start);
  if p_reason is null or p_reason not in ('sexual','violence','hate','impersonation','other')
    or p_details is null or length(p_details)>1000 then
    raise invalid_parameter_value using message='Invalid report reason or details.';
  end if;
  perform 1 from public.profiles where id=auth.uid() for update;
  if (select count(*) from private.content_reports where reporter_id=auth.uid()
      and created_at>clock_timestamp()-interval '1 day')>=20 then
    raise check_violation using message='Daily report limit reached. Contact support for urgent reports.';
  end if;
  if p_photo_path is not null and not exists(select 1 from public.profiles
    where id=v_target and photo_path=p_photo_path) then
    raise invalid_parameter_value using message='Photo changed. Refresh leaderboard before reporting.';
  end if;
  select id into v_id from private.content_reports where reporter_id=auth.uid()
    and target_id=v_target and photo_path is not distinct from p_photo_path and status='pending' limit 1;
  if v_id is not null then return v_id; end if;
  insert into private.content_reports(reporter_id,target_id,photo_path,reason,details)
    values(auth.uid(),v_target,p_photo_path,p_reason,trim(p_details)) returning id into v_id;
  return v_id;
end;
$$;

create function public.block_leaderboard_user(p_entry_id text,p_period text,p_start timestamptz)
returns void language plpgsql security definer set search_path='' as $$
declare v_target uuid;
begin
  v_target:=private.resolve_leaderboard_target(p_entry_id,p_period,p_start);
  perform 1 from public.profiles where id=auth.uid() for update;
  if (select count(*) from private.user_blocks where blocker_id=auth.uid())>=500 then
    raise check_violation using message='Block limit reached. Manage blocked users.';
  end if;
  insert into private.user_blocks(blocker_id,blocked_id,label)
    values(auth.uid(),v_target,'Pelajar-'||upper(substr(p_entry_id,1,4))) on conflict do nothing;
end;
$$;
create function public.get_blocked_leaderboard_users()
returns jsonb language sql stable security definer set search_path='' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id',id,'label',label,
    'createdAt',created_at) order by created_at desc),'[]'::jsonb)
  from private.user_blocks where blocker_id=auth.uid();
$$;
create function public.unblock_leaderboard_user(p_block_id uuid)
returns void language sql security definer set search_path='' as $$
  delete from private.user_blocks where id=p_block_id and blocker_id=auth.uid();
$$;
create function public.is_content_moderator()
returns boolean language sql stable security definer set search_path='' as $$
  select exists(select 1 from private.content_moderators where user_id=auth.uid());
$$;
create function public.get_content_reports(p_include_reviewed boolean default false,p_offset integer default 0)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
  if not public.is_content_moderator() then raise insufficient_privilege using message='Moderator access required.'; end if;
  if p_offset is null or p_offset<0 or p_offset>1000000 then raise invalid_parameter_value; end if;
  return (select coalesce(jsonb_agg(to_jsonb(r) order by r.created_at),'[]'::jsonb) from (
    select r.id,r.photo_path,r.reason,r.details,r.status,r.created_at,r.reviewed_at,
      exists(select 1 from private.photo_restrictions x where x.user_id=r.target_id) as restricted,
      (select coalesce(jsonb_agg(jsonb_build_object('action',a.action,'note',a.note,'createdAt',a.created_at)
        order by a.created_at),'[]'::jsonb) from private.content_moderation_actions a where a.report_id=r.id) as actions
    from private.content_reports r where p_include_reviewed or r.status='pending'
    order by r.created_at,r.id limit 100 offset p_offset
  ) r);
end;
$$;
create function public.review_content_report(p_report_id uuid,p_action text,p_note text)
returns void language plpgsql security definer set search_path='' as $$
declare v_report private.content_reports; v_target uuid;
begin
  if not public.is_content_moderator() then raise insufficient_privilege using message='Moderator access required.'; end if;
  if p_action is null or p_action not in ('dismiss','remove_photo','restrict_photos','restore_photos')
    or p_note is null or length(trim(p_note)) not between 3 and 1000 then
    raise invalid_parameter_value using message='Action and review note required.';
  end if;
  select target_id into v_target from private.content_reports where id=p_report_id;
  if v_target is null then raise invalid_parameter_value using message='Report unavailable.'; end if;
  perform 1 from public.profiles where id=v_target for update;
  select * into v_report from private.content_reports where id=p_report_id for update;
  if v_report.status<>'pending' and p_action<>'restore_photos' then
    raise check_violation using message='Report already reviewed. Refresh queue.';
  end if;
  if p_action='remove_photo' and v_report.photo_path is null then
    raise invalid_parameter_value using message='Report has no photo.';
  end if;
  if p_action in ('remove_photo','restrict_photos') then
    if v_report.photo_path is not null then
      insert into private.hidden_profile_photos(name,user_id) values(v_report.photo_path,v_target) on conflict do nothing;
    end if;
    if p_action='restrict_photos' then
      insert into private.photo_restrictions(user_id) values(v_target) on conflict do nothing;
    end if;
    update public.profiles set photo_path=null where id=v_target
      and (photo_path=v_report.photo_path or p_action='restrict_photos');
  elsif p_action='restore_photos' then
    delete from private.photo_restrictions where user_id=v_target;
  end if;
  update private.content_reports set status=case when p_action='dismiss' then 'dismissed' else 'actioned' end,
    reviewed_at=clock_timestamp() where id=p_report_id;
  insert into private.content_moderation_actions(report_id,moderator_id,action,note)
    values(p_report_id,auth.uid(),p_action,trim(p_note));
end;
$$;

create or replace function private.can_read_leaderboard_photo(p_path text)
returns boolean language sql stable security definer set search_path='' as $$
  select auth.uid() is not null and (
    (public.is_content_moderator() and exists(select 1 from private.content_reports where photo_path=p_path))
    or exists(select 1 from public.profiles p where p.photo_path=p_path and p.leaderboard_opt_in
      and not exists(select 1 from private.hidden_profile_photos where name=p_path)
      and not exists(select 1 from private.photo_restrictions where user_id=p.id)
      and not exists(select 1 from private.user_blocks b where
        (b.blocker_id=auth.uid() and b.blocked_id=p.id) or (b.blocker_id=p.id and b.blocked_id=auth.uid())))
  );
$$;

create or replace function public.get_profile_photo_capacity(p_user_id uuid)
returns jsonb language sql stable security definer set search_path='' as $$
  select jsonb_build_object('remainingSlots',greatest(0,3-coalesce(a.object_count,0)),
    'deletingAccount',coalesce(a.deleting_account,false),
    'photosRestricted',exists(select 1 from private.photo_restrictions where user_id=p_user_id))
  from (select p_user_id as id) u left join private.profile_photo_accounts a on a.user_id=u.id;
$$;

revoke all on function public.accept_profile_content_policy(text),
  public.report_leaderboard_content(text,text,timestamptz,text,text,text),
  public.block_leaderboard_user(text,text,timestamptz),public.get_blocked_leaderboard_users(),
  public.unblock_leaderboard_user(uuid),public.is_content_moderator(),
  public.get_content_reports(boolean,integer),public.review_content_report(uuid,text,text) from public,anon;
grant execute on function public.accept_profile_content_policy(text),
  public.report_leaderboard_content(text,text,timestamptz,text,text,text),
  public.block_leaderboard_user(text,text,timestamptz),public.get_blocked_leaderboard_users(),
  public.unblock_leaderboard_user(uuid),public.is_content_moderator(),
  public.get_content_reports(boolean,integer),public.review_content_report(uuid,text,text) to authenticated;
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

    where (ranked.rank <= p_limit or ranked.is_current_user = true)
      and not exists(select 1 from private.user_blocks b where
        (b.blocker_id=v_user_id and b.blocked_id=ranked.user_id)
        or (b.blocker_id=ranked.user_id and b.blocked_id=v_user_id))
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
        case when exists(select 1 from private.hidden_profile_photos h where h.name=selected.photo_path) or exists(select 1 from private.photo_restrictions r where r.user_id=selected.user_id) then null else selected.photo_path end,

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

commit;
