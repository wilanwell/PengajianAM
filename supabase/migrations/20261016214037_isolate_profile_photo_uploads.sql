begin;
-- Retire the old namespace after API-copy verification. Old signed upload
-- capabilities then target a nonexistent bucket, including after account deletion.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('profile-photos-v2','profile-photos-v2',false,5242880,array['image/jpeg','image/png','image/webp']);
create table private.profile_photo_bucket_cutover(
  singleton boolean primary key default true check(singleton), ready boolean not null default false
);
insert into private.profile_photo_bucket_cutover(singleton) values(true);
alter table private.profile_photo_bucket_cutover enable row level security;
revoke all on private.profile_photo_bucket_cutover from public,anon,authenticated;
create policy profile_photos_v2_read on storage.objects for select to authenticated
using(bucket_id='profile-photos-v2' and (private.owns_profile_photo(name) or private.can_read_leaderboard_photo(name)));
create policy profile_photos_v2_no_client_insert on storage.objects as restrictive for insert to authenticated with check(bucket_id<>'profile-photos-v2');
create policy profile_photos_v2_no_client_update on storage.objects as restrictive for update to authenticated using(bucket_id<>'profile-photos-v2') with check(bucket_id<>'profile-photos-v2');
create policy profile_photos_v2_no_client_delete on storage.objects as restrictive for delete to authenticated using(bucket_id<>'profile-photos-v2');

create or replace function public.reserve_profile_photo(p_user_id uuid,p_extension text)
returns text language plpgsql security definer set search_path='' as $$
declare v_name text; v_count integer;
begin
  if not exists(select 1 from private.profile_photo_bucket_cutover where singleton and ready) then
    raise check_violation using message='Profile photo maintenance in progress. Retry shortly.';
  end if;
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

create or replace function public.finish_profile_photo_upload(p_user_id uuid,p_name text)
returns void language plpgsql security definer set search_path='' as $$
begin
  perform 1 from private.profile_photo_accounts where user_id=p_user_id for update;
  if not exists(select 1 from storage.objects where bucket_id='profile-photos-v2' and name=p_name) then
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
    select 1 from private.profile_photo_allocations a join storage.objects o on o.name=a.name and o.bucket_id='profile-photos-v2'
    where a.user_id=new.id and a.name=new.photo_path and a.state='stored'
  ) then raise check_violation using message='Profile photo must belong to this user and must be ready.'; end if;
  return new;
end;
$$;

create or replace function public.claim_profile_photo_cleanup(p_user_id uuid,p_delete_account boolean default false)
returns table(name text) language plpgsql security definer set search_path='' as $$
begin
  if not exists(select 1 from private.profile_photo_bucket_cutover where singleton and ready) then
    raise check_violation using message='Profile photo maintenance in progress. Retry shortly.';
  end if;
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

create or replace function public.finish_profile_photo_cleanup(p_user_id uuid,p_names text[])
returns void language plpgsql security definer set search_path='' as $$
declare v_deleted integer;
begin
  perform 1 from private.profile_photo_accounts where user_id=p_user_id for update;
  if exists(select 1 from storage.objects where bucket_id='profile-photos-v2' and name=any(p_names)) then
    raise check_violation using message='Storage removal not completed.';
  end if;
  delete from private.profile_photo_allocations where user_id=p_user_id and name=any(p_names) and state='cleanup';
  get diagnostics v_deleted=row_count;
  update private.profile_photo_accounts set object_count=greatest(0,object_count-v_deleted) where user_id=p_user_id;
end;
$$;

create function public.activate_profile_photo_bucket()
returns void language plpgsql security definer set search_path='' as $$
begin
  if exists(select 1 from storage.buckets where id='profile-photos') then
    raise check_violation using message='Retire the legacy bucket using Storage API first.';
  end if;
  if not exists(select 1 from storage.buckets where id='profile-photos-v2' and not public
    and file_size_limit=5242880 and allowed_mime_types=array['image/jpeg','image/png','image/webp']) then
    raise check_violation using message='Replacement bucket configuration invalid.';
  end if;
  if exists(select 1 from private.profile_photo_allocations a where a.state='stored'
    and not exists(select 1 from storage.objects o where o.bucket_id='profile-photos-v2' and o.name=a.name))
    or exists(select 1 from storage.objects o where o.bucket_id='profile-photos-v2'
      and not exists(select 1 from private.profile_photo_allocations a where a.name=o.name)) then
    raise check_violation using message='Verify all copied photos and their allocation ledger first.';
  end if;
  update private.profile_photo_bucket_cutover set ready=true where singleton;
end;
$$;
revoke all on function public.activate_profile_photo_bucket() from public,anon,authenticated;
grant execute on function public.activate_profile_photo_bucket() to service_role;
create or replace function public.get_profile_photo_capacity(p_user_id uuid)
returns jsonb language sql stable security definer set search_path='' as $$
  select jsonb_build_object('remainingSlots',greatest(0,3-coalesce(a.object_count,0)),
    'deletingAccount',coalesce(a.deleting_account,false),
    'photosRestricted',exists(select 1 from private.photo_restrictions where user_id=p_user_id),
    'photosReady',exists(select 1 from private.profile_photo_bucket_cutover where singleton and ready))
  from (select p_user_id as id) u left join private.profile_photo_accounts a on a.user_id=u.id;
$$;
commit;
