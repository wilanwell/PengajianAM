begin;
-- Application-owned reservations enforce quota without modifying managed Storage.
create table private.profile_photo_accounts (
  user_id uuid primary key references auth.users(id) on delete cascade,
  object_count integer not null default 0 check(object_count>=0),
  deleting_account boolean not null default false
);
create table private.profile_photo_allocations (
  name text primary key check(name ~ '^[a-f0-9]{32}\.(jpg|png|webp)$'),
  user_id uuid not null references auth.users(id) on delete cascade,
  state text not null check(state in ('reserved','stored','cleanup')),
  created_at timestamptz not null default clock_timestamp()
);
create index profile_photo_allocations_owner_idx on private.profile_photo_allocations(user_id,created_at);
create table private.profile_photo_cleanup (
  name text primary key references private.profile_photo_allocations(name) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  claimed_at timestamptz not null default clock_timestamp()
);
alter table private.profile_photo_accounts enable row level security;
alter table private.profile_photo_allocations enable row level security;
alter table private.profile_photo_cleanup enable row level security;
revoke all on private.profile_photo_accounts,private.profile_photo_allocations,private.profile_photo_cleanup from public,anon,authenticated;

-- Existing owned photos are retained, including accounts already over quota.
insert into private.profile_photo_allocations(name,user_id,state,created_at)
select o.name,u.id,'stored',o.created_at from storage.objects o
join auth.users u on o.owner_id=u.id::text where o.bucket_id='profile-photos';
insert into private.profile_photo_accounts(user_id,object_count)
select user_id,count(*)::integer from private.profile_photo_allocations group by user_id;

-- Client writes (including signed-upload creation, copies and overwrites) are closed.
-- Only the verified upload/cleanup Edge Functions use the Storage service API.
drop policy profile_photos_insert on storage.objects;
drop policy profile_photos_delete_unused on storage.objects;
create policy profile_photos_no_client_insert on storage.objects as restrictive for insert to authenticated with check(bucket_id<>'profile-photos');
create policy profile_photos_no_client_update on storage.objects as restrictive for update to authenticated using(bucket_id<>'profile-photos') with check(bucket_id<>'profile-photos');
create policy profile_photos_no_client_delete on storage.objects as restrictive for delete to authenticated using(bucket_id<>'profile-photos');

create function private.can_allocate_profile_photo(p_user_id uuid)
returns boolean language sql security definer set search_path='' as $$ select true; $$;
revoke all on function private.can_allocate_profile_photo(uuid) from public,anon,authenticated;

create function public.reserve_profile_photo(p_user_id uuid,p_extension text)
returns text language plpgsql security definer set search_path='' as $$
declare v_name text; v_count integer;
begin
  if p_extension is null or p_extension not in ('jpg','png','webp') then raise invalid_parameter_value; end if;
  perform 1 from public.profiles where id=p_user_id for update;
  if not found or not private.can_allocate_profile_photo(p_user_id) then
    raise check_violation using message='Profile photo upload is not permitted.';
  end if;
  insert into private.profile_photo_accounts as a(user_id,object_count) values(p_user_id,1)
    on conflict(user_id) do update set object_count=a.object_count+1
    where a.object_count<3 and not a.deleting_account returning object_count into v_count;
  if v_count is null then raise exception 'PROFILE_PHOTO_QUOTA'; end if;
  v_name:=replace(gen_random_uuid()::text,'-','')||'.'||p_extension;
  insert into private.profile_photo_allocations(name,user_id,state) values(v_name,p_user_id,'reserved');
  return v_name;
end;
$$;
create function public.finish_profile_photo_upload(p_user_id uuid,p_name text)
returns void language plpgsql security definer set search_path='' as $$
begin
  perform 1 from private.profile_photo_accounts where user_id=p_user_id for update;
  if not exists(select 1 from storage.objects where bucket_id='profile-photos' and name=p_name) then
    raise check_violation using message='Uploaded photo unavailable.';
  end if;
  update private.profile_photo_allocations set state='stored'
    where user_id=p_user_id and name=p_name and state='reserved';
  if not found then raise check_violation using message='Upload reservation unavailable.'; end if;
end;
$$;
create or replace function private.validate_profile_photo_owner()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  if tg_op='UPDATE' and new.photo_path is not distinct from old.photo_path then return new; end if;
  insert into private.profile_photo_accounts(user_id) values(new.id) on conflict do nothing;
  perform 1 from private.profile_photo_accounts where user_id=new.id for update;
  if exists(select 1 from private.profile_photo_accounts where user_id=new.id and deleting_account) then
    raise check_violation using message='Account deletion is in progress.';
  end if;
  if new.photo_path is not null and not exists(
    select 1 from private.profile_photo_allocations a join storage.objects o on o.name=a.name and o.bucket_id='profile-photos'
    where a.user_id=new.id and a.name=new.photo_path and a.state='stored'
  ) then raise check_violation using message='Profile photo must belong to this user and must be ready.'; end if;
  return new;
end;
$$;
revoke all on function private.validate_profile_photo_owner() from public,anon,authenticated;

create function private.owns_profile_photo(p_name text)
returns boolean language sql stable security definer set search_path='' as $$
  select exists(select 1 from private.profile_photo_allocations where name=p_name and user_id=auth.uid());
$$;
revoke all on function private.owns_profile_photo(text) from public,anon;
grant execute on function private.owns_profile_photo(text) to authenticated;
drop policy profile_photos_read on storage.objects;
create policy profile_photos_read on storage.objects for select to authenticated
using(bucket_id='profile-photos' and (private.owns_profile_photo(name) or private.can_read_leaderboard_photo(name)));

create function public.claim_profile_photo_cleanup(p_user_id uuid,p_delete_account boolean default false)
returns table(name text) language plpgsql security definer set search_path='' as $$
begin
  insert into private.profile_photo_accounts(user_id) values(p_user_id) on conflict do nothing;
  perform 1 from private.profile_photo_accounts where user_id=p_user_id for update;
  -- An in-flight upload must finish before account deletion can proceed. Edge
  -- workers have a bounded lifetime; only reservations older than 24h may expire.
  if p_delete_account then
    if exists(select 1 from private.profile_photo_allocations where user_id=p_user_id and state='reserved'
      and created_at>clock_timestamp()-interval '24 hours') then
      raise check_violation using message='Photo upload in progress. Retry account deletion shortly.';
    end if;
    update private.profile_photo_accounts set deleting_account=true where user_id=p_user_id;
  end if;
  insert into private.profile_photo_cleanup(name,user_id)
  select a.name,p_user_id from private.profile_photo_allocations a where a.user_id=p_user_id
    and (p_delete_account or (a.created_at<clock_timestamp()-interval '24 hours'
      and not exists(select 1 from public.profiles p where p.id=p_user_id and p.photo_path=a.name))) on conflict do nothing;
  update private.profile_photo_allocations a set state='cleanup' where a.user_id=p_user_id
    and exists(select 1 from private.profile_photo_cleanup c where c.name=a.name);
  return query select c.name from private.profile_photo_cleanup c where c.user_id=p_user_id;
end;
$$;
create function public.claim_unused_profile_photo(p_user_id uuid,p_name text)
returns void language plpgsql security definer set search_path='' as $$
begin
  perform 1 from private.profile_photo_accounts where user_id=p_user_id for update;
  if exists(select 1 from public.profiles where id=p_user_id and photo_path=p_name) then
    raise check_violation using message='Active photo cannot be removed.';
  end if;
  insert into private.profile_photo_cleanup(name,user_id)
    select a.name,p_user_id from private.profile_photo_allocations a
    where a.name=p_name and a.user_id=p_user_id and a.state='stored' on conflict do nothing;
  update private.profile_photo_allocations a set state='cleanup' where a.name=p_name
    and a.user_id=p_user_id and exists(select 1 from private.profile_photo_cleanup c where c.name=a.name);
end;
$$;
create function public.finish_profile_photo_cleanup(p_user_id uuid,p_names text[])
returns void language plpgsql security definer set search_path='' as $$
declare v_deleted integer;
begin
  perform 1 from private.profile_photo_accounts where user_id=p_user_id for update;
  if exists(select 1 from storage.objects where bucket_id='profile-photos' and name=any(p_names)) then
    raise check_violation using message='Storage removal not completed.';
  end if;
  delete from private.profile_photo_allocations where user_id=p_user_id and name=any(p_names) and state='cleanup';
  get diagnostics v_deleted=row_count;
  update private.profile_photo_accounts set object_count=greatest(0,object_count-v_deleted) where user_id=p_user_id;
end;
$$;
create function public.get_profile_photo_capacity(p_user_id uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('remainingSlots',greatest(0,3-coalesce(a.object_count,0)),
   'deletingAccount',coalesce(a.deleting_account,false))
 from (select p_user_id as id) u left join private.profile_photo_accounts a on a.user_id=u.id;
$$;
revoke all on function public.reserve_profile_photo(uuid,text),public.finish_profile_photo_upload(uuid,text),
 public.claim_profile_photo_cleanup(uuid,boolean),public.claim_unused_profile_photo(uuid,text),
 public.finish_profile_photo_cleanup(uuid,text[]),public.get_profile_photo_capacity(uuid) from public,anon,authenticated;
grant execute on function public.reserve_profile_photo(uuid,text),public.finish_profile_photo_upload(uuid,text),
 public.claim_profile_photo_cleanup(uuid,boolean),public.claim_unused_profile_photo(uuid,text),
 public.finish_profile_photo_cleanup(uuid,text[]),public.get_profile_photo_capacity(uuid) to service_role;

-- =========================================================
-- RESET DATA PEMBELAJARAN PENGGUNA SEMASA
-- =========================================================

create or replace function public.reset_my_learning_data()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid;
  v_default_display_name text;
begin
  v_user_id := auth.uid();

  if v_user_id is null then
    raise exception using
      errcode = '42501',
      message = 'Authentication required.';
  end if;

  select
    nullif(
      trim(
        coalesce(
          auth_user.raw_user_meta_data
            ->> 'display_name',
          split_part(
            coalesce(auth_user.email, ''),
            '@',
            1
          )
        )
      ),
      ''
    )
  into v_default_display_name
  from auth.users as auth_user
  where auth_user.id = v_user_id;

  if v_default_display_name is null
     or char_length(v_default_display_name) < 2 then
    v_default_display_name := 'Pelajar';
  end if;

  v_default_display_name :=
    left(v_default_display_name, 30);

  delete from public.mistake_book_items where user_id = v_user_id;

  -- Memadam attempt akan turut memadam attempt items
  -- melalui ON DELETE CASCADE.
  delete from public.quiz_attempts
  where user_id = v_user_id;

  -- Padam sesi kuiz yang masih belum selesai.
  delete from private.quiz_sessions
  where user_id = v_user_id;

  insert into public.user_progress (
    user_id,
    total_xp,
    weekly_xp,
    monthly_xp,
    completed_quizzes,
    total_correct_answers,
    total_quiz_questions,
    highest_score,
    completed_topics,
    current_streak_days,
    best_streak_days,
    weekly_answered_questions
  )
  values (
    v_user_id,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    array[0, 0, 0, 0, 0, 0, 0]
  )
  on conflict (user_id)
  do update set
    total_xp = 0,
    weekly_xp = 0,
    monthly_xp = 0,
    completed_quizzes = 0,
    total_correct_answers = 0,
    total_quiz_questions = 0,
    highest_score = 0,
    completed_topics = 0,
    current_streak_days = 0,
    best_streak_days = 0,
    weekly_answered_questions =
      array[0, 0, 0, 0, 0, 0, 0];

  update public.profiles
  set display_name = v_default_display_name
  where id = v_user_id;
end;
$$;

revoke execute
on function public.reset_my_learning_data()
from public, anon;

grant execute
on function public.reset_my_learning_data()
to authenticated;

alter table public.profiles drop constraint profiles_leaderboard_consent_consistency;
update public.profiles set leaderboard_opt_in=false, leaderboard_consent_at=null, leaderboard_consent_version=null
where leaderboard_opt_in and leaderboard_consent_version is distinct from '1.1';
alter table public.profiles add constraint profiles_leaderboard_consent_consistency check (
 (not leaderboard_opt_in and leaderboard_consent_at is null and leaderboard_consent_version is null) or
 (leaderboard_opt_in and leaderboard_consent_at is not null and leaderboard_consent_version='1.1'));
create or replace function
public.get_my_leaderboard_preference()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid;

  v_opt_in boolean;
  v_consent_at timestamptz;
  v_consent_version text;
begin
  v_user_id := auth.uid();

  if v_user_id is null then
    raise exception using
      errcode = '42501',
      message =
        'Authentication required.';
  end if;

  select
    profile.leaderboard_opt_in,
    profile.leaderboard_consent_at,
    profile.leaderboard_consent_version
  into
    v_opt_in,
    v_consent_at,
    v_consent_version
  from public.profiles as profile
  where profile.id = v_user_id;

  if not found then
    raise exception using
      errcode = '22023',
      message =
        'User profile was not found.';
  end if;

  return jsonb_build_object(
    'optedIn',
    v_opt_in,

    'consentAt',
    v_consent_at,

    'consentVersion',
    v_consent_version,

    'requiredConsentVersion',
    '1.1',

    'serverTime',
    clock_timestamp()
  );
end;
$$;

revoke execute
on function
public.get_my_leaderboard_preference()
from public, anon, authenticated;

grant execute
on function
public.get_my_leaderboard_preference()
to authenticated;


-- =========================================================
-- 5. CHANGE MY LEADERBOARD PARTICIPATION
-- =========================================================

create or replace function
public.set_my_leaderboard_participation(
  p_opt_in boolean,
  p_consent_version text default '1.1'
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid;

  v_normalized_version text;
  v_changed_at timestamptz;

  v_consent_at timestamptz;
  v_stored_version text;
begin
  v_user_id := auth.uid();

  if v_user_id is null then
    raise exception using
      errcode = '42501',
      message =
        'Authentication required.';
  end if;

  if p_opt_in is null then
    raise exception using
      errcode = '22023',
      message =
        'opt_in is required.';
  end if;

  v_normalized_version :=
    nullif(
      trim(
        coalesce(
          p_consent_version,
          ''
        )
      ),
      ''
    );

  if v_normalized_version is null
     or char_length(
       v_normalized_version
     ) > 20 then
    raise exception using
      errcode = '22023',
      message =
        'consent_version is invalid.';
  end if;

  v_changed_at := clock_timestamp();

  if p_opt_in and v_normalized_version <> '1.1' then
    raise exception using errcode='22023', message='Current leaderboard consent is required.';
  end if;

  if p_opt_in then
    v_consent_at := v_changed_at;
    v_stored_version :=
      v_normalized_version;

  else
    v_consent_at := null;
    v_stored_version := null;
  end if;

  update public.profiles
  set
    leaderboard_opt_in =
      p_opt_in,

    leaderboard_consent_at =
      v_consent_at,

    leaderboard_consent_version =
      v_stored_version
  where id = v_user_id;

  if not found then
    raise exception using
      errcode = '22023',
      message =
        'User profile was not found.';
  end if;

  insert into
  private.leaderboard_consent_events (
    user_id,
    opted_in,
    policy_version,
    changed_at
  )
  values (
    v_user_id,
    p_opt_in,
    v_normalized_version,
    v_changed_at
  );

  return jsonb_build_object(
    'optedIn',
    p_opt_in,

    'consentAt',
    v_consent_at,

    'consentVersion',
    v_stored_version,

    'requiredConsentVersion',
    '1.1',

    'changedAt',
    v_changed_at,

    'serverTime',
    clock_timestamp()
  );
end;
$$;

revoke execute
on function
public.set_my_leaderboard_participation(
  boolean,
  text
)
from public, anon, authenticated;

grant execute
on function
public.set_my_leaderboard_participation(
  boolean,
  text
)
to authenticated;
commit;
