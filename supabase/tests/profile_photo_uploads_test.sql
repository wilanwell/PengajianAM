-- Synthetic metadata only. No real files are uploaded or removed, and all rows roll back.
begin;
insert into auth.users (id,email,raw_user_meta_data) values
 ('11111111-1111-4111-8111-111111111163','photo-one-test@example.com','{"display_name":"Photo One"}'),
 ('22222222-2222-4222-8222-222222222263','photo-two-test@example.com','{"display_name":"Private Two"}'),
 ('33333333-3333-4333-8333-333333333363','photo-out-test@example.com','{"display_name":"Photo Out"}');

insert into private.content_acceptances(user_id,version)
select id,'1.0' from auth.users where email like 'photo-%-test@example.com';
insert into storage.objects (bucket_id,name,owner_id,metadata) values
 ('profile-photos-v2','aaaaaaaaaaaaaaaaaaaaaaaaaaaaaa63.jpg','11111111-1111-4111-8111-111111111163','{"mimetype":"image/jpeg","size":100}'),
 ('profile-photos-v2','bbbbbbbbbbbbbbbbbbbbbbbbbbbbbb63.png','22222222-2222-4222-8222-222222222263','{"mimetype":"image/png","size":100}'),
 ('profile-photos-v2','cccccccccccccccccccccccccccccc63.webp','33333333-3333-4333-8333-333333333363','{"mimetype":"image/webp","size":100}'),
 ('profile-photos-v2','dddddddddddddddddddddddddddddd63.jpg','11111111-1111-4111-8111-111111111163','{"mimetype":"image/jpeg","size":100}');

-- Model pre-existing Storage metadata with its server-owned allocation ledger.
insert into private.profile_photo_allocations(name,user_id,state)
select name,owner_id::uuid,'stored' from storage.objects where bucket_id='profile-photos-v2'
  and owner_id in ('11111111-1111-4111-8111-111111111163','22222222-2222-4222-8222-222222222263','33333333-3333-4333-8333-333333333363');
insert into private.profile_photo_accounts(user_id,object_count)
select user_id,count(*)::integer from private.profile_photo_allocations
where user_id in ('11111111-1111-4111-8111-111111111163','22222222-2222-4222-8222-222222222263','33333333-3333-4333-8333-333333333363') group by user_id
on conflict(user_id) do update set object_count=excluded.object_count;

update public.profiles set photo_path='aaaaaaaaaaaaaaaaaaaaaaaaaaaaaa63.jpg',
 leaderboard_opt_in=true, leaderboard_consent_at=now(), leaderboard_consent_version='1.1'
 where id='11111111-1111-4111-8111-111111111163';
update public.profiles set photo_path='bbbbbbbbbbbbbbbbbbbbbbbbbbbbbb63.png',
 leaderboard_opt_in=true, leaderboard_consent_at=now(), leaderboard_consent_version='1.1'
 where id='22222222-2222-4222-8222-222222222263';
update public.profiles set photo_path='cccccccccccccccccccccccccccccc63.webp'
 where id='33333333-3333-4333-8333-333333333363';

set local request.jwt.claim.sub='11111111-1111-4111-8111-111111111163';
set local role authenticated;
do $$
declare snapshot jsonb; period text; changed integer;
begin
 if (select count(*) from storage.objects where bucket_id='profile-photos-v2') != 3 then
   raise exception 'Own photos and opted-in active photo must be readable, opted-out photo hidden';
 end if;
 if exists(select 1 from public.profiles where id!=auth.uid()) then
   raise exception 'Private profile rows leaked';
 end if;
 foreach period in array array['weekly','monthly'] loop
   snapshot := public.get_leaderboard_v2(period,100);
   if not exists(select 1 from jsonb_array_elements(snapshot->'entries') e
     where (e->>'isCurrentUser')::boolean and e->>'photoPath'='aaaaaaaaaaaaaaaaaaaaaaaaaaaaaa63.jpg') then
     raise exception 'Own photo missing from %',period;
   end if;
   if not exists(select 1 from jsonb_array_elements(snapshot->'entries') e
     where not (e->>'isCurrentUser')::boolean and e->>'photoPath'='bbbbbbbbbbbbbbbbbbbbbbbbbbbbbb63.png') then
     raise exception 'Other participant photo missing from %',period;
   end if;
   if snapshot::text like '%Private Two%' or snapshot::text like '%cccccccccccccccccccccccccccccc63%' then
     raise exception 'Opt-out or private name leaked';
   end if;
 end loop;
 begin
   update public.profiles set photo_path='bbbbbbbbbbbbbbbbbbbbbbbbbbbbbb63.png' where id=auth.uid();
   raise exception 'Borrowed photo accepted';
 exception when check_violation then null; end;
 begin
   update public.profiles set photo_path='eeeeeeeeeeeeeeeeeeeeeeeeeeeeee63.jpg' where id=auth.uid();
   raise exception 'Nonexistent photo accepted';
 exception when check_violation then null; end;
 begin
   insert into storage.objects(bucket_id,name,owner_id)
    values('profile-photos-v2','eeeeeeeeeeeeeeeeeeeeeeeeeeeeee63.jpg','22222222-2222-4222-8222-222222222263');
   raise exception 'Other-owner upload accepted';
 exception when insufficient_privilege or check_violation then null; end;
 begin
   insert into storage.objects(bucket_id,name,owner_id)
    values('profile-photos-v2','../bad.jpg',auth.uid()::text);
   raise exception 'Bad path accepted';
 exception when insufficient_privilege or check_violation then null; end;
 update storage.objects set metadata='{"size":999}' where name='bbbbbbbbbbbbbbbbbbbbbbbbbbbbbb63.png';
 get diagnostics changed=row_count;
 if changed!=0 then raise exception 'Other photo overwrite permitted'; end if;
 update public.profiles set photo_path='dddddddddddddddddddddddddddddd63.jpg',semester_label='Semester 2' where id=auth.uid();
 if (select photo_path from public.profiles where id=auth.uid())!='dddddddddddddddddddddddddddddd63.jpg' then
   raise exception 'Replacement did not persist';
 end if;
 update public.profiles set photo_path=null,avatar_id='book' where id=auth.uid();
 if (select photo_path from public.profiles where id=auth.uid()) is not null then
   raise exception 'Switching to icon did not clear photo';
 end if;
end;
$$;
reset role;

-- Opting out revokes other users' ability to obtain a fresh signed URL.
update public.profiles set leaderboard_opt_in=false,leaderboard_consent_at=null,leaderboard_consent_version=null
 where id='22222222-2222-4222-8222-222222222263';
set local role authenticated;
do $$ begin
 if exists(select 1 from storage.objects where name='bbbbbbbbbbbbbbbbbbbbbbbbbbbbbb63.png') then
   raise exception 'Opt-out photo remains readable';
 end if;
end; $$;
reset role;
set local role anon;
do $$ begin
 if exists(select 1 from storage.objects where bucket_id='profile-photos-v2') then
   raise exception 'Anonymous photo access permitted';
 end if;
end; $$;
reset role;
do $$ begin
 if not exists(select 1 from storage.buckets where id='profile-photos-v2' and public=false
   and file_size_limit=5242880 and allowed_mime_types=array['image/jpeg','image/png','image/webp']) then
   raise exception 'Bucket restrictions incorrect';
 end if;
end; $$;
rollback;
select 'PASS: photo persistence, replacement, owner isolation, private storage, opt-out and rankings' as result;
