-- TEST DATABASE ONLY. Load once before SQL suites in the same database session.
-- This temporary helper models the trusted Edge reservation/API/finalization
-- sequence using synthetic metadata. Never use it for real Storage uploads.
create function pg_temp.test_photo_upload(p_user uuid,p_name text)
returns void language plpgsql security definer set search_path='' as $$
declare reserved text;
begin
  reserved:=public.reserve_profile_photo(p_user,split_part(p_name,'.',2));
  update private.profile_photo_allocations set name=p_name where name=reserved;
  insert into storage.objects(bucket_id,name,metadata)
    values('profile-photos-v2',p_name,'{"size":100}');
  perform public.finish_profile_photo_upload(p_user,p_name);
end;
$$;
grant execute on function pg_temp.test_photo_upload(uuid,text) to authenticated;
