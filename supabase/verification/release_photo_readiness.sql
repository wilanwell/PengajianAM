-- Run after verified Storage API copy, retirement and activate_profile_photo_bucket.
-- This checks metadata/access only; it never deletes blobs or learning data.
begin;
do $$ begin
 if exists(select 1 from storage.buckets where id='profile-photos') then
   raise exception 'Legacy bucket still exists';
 end if;
 if not exists(select 1 from private.profile_photo_bucket_cutover where singleton and ready) then
   raise exception 'Cutover is not active';
 end if;
 if exists(select 1 from storage.objects o where o.bucket_id='profile-photos-v2'
   and not exists(select 1 from private.profile_photo_allocations a where a.name=o.name)) then
   raise exception 'Untracked photo';
 end if;
 if exists(select 1 from private.profile_photo_accounts a where a.object_count<>
   (select count(*) from private.profile_photo_allocations p where p.user_id=a.user_id)) then
   raise exception 'Allocation counter drift';
 end if;
 if not exists(select 1 from pg_constraint c join pg_attribute a
   on a.attrelid=c.conrelid and a.attnum=any(c.conkey)
   where c.conrelid='storage.objects'::regclass and c.confrelid='storage.buckets'::regclass
     and c.contype='f' and a.attname='bucket_id') then
   raise exception 'Storage bucket foreign key is required for late legacy upload rejection';
 end if;
 if exists(select 1 from pg_class c join pg_namespace n on n.oid=c.relnamespace
   where n.nspname='private' and c.relkind='r' and c.relname in
    ('profile_photo_accounts','profile_photo_allocations','profile_photo_cleanup',
     'content_reports','content_moderators','content_moderation_actions','user_blocks',
     'photo_restrictions','hidden_profile_photos','content_acceptances','profile_photo_bucket_cutover')
   and not c.relrowsecurity) then raise exception 'Private table missing RLS'; end if;
 if has_function_privilege('authenticated','public.reserve_profile_photo(uuid,text)','execute')
   or has_function_privilege('authenticated','public.finish_profile_photo_cleanup(uuid,text[])','execute')
   or has_function_privilege('anon','public.review_content_report(uuid,text,text)','execute')
   or has_table_privilege('authenticated','private.content_reports','select') then
   raise exception 'Privileged endpoint/table exposed';
 end if;
 perform set_config('request.jwt.claim.sub',(select user_id::text from private.content_moderators limit 1),true);
end; $$;
set local role authenticated;
do $$ begin
 if not public.is_content_moderator() then raise exception 'Configured moderator role unavailable'; end if;
 if jsonb_typeof(public.get_content_reports(false,0))<>'array' then raise exception 'Moderator queue invalid'; end if;
end; $$;
reset role;
select set_config('request.jwt.claim.sub','',true);
set local role authenticated;
do $$ begin
 if public.is_content_moderator() then raise exception 'Anonymous identity is moderator'; end if;
 begin perform public.get_content_reports(false,0); raise exception 'Reports available without moderator';
 exception when insufficient_privilege then null; end;
end; $$;
reset role;
select 'PASS: private photo bucket, ownership ledger, counters, role boundary and legacy namespace retirement' as verification;
commit;
