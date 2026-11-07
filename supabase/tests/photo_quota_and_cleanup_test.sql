-- Isolated synthetic metadata only. Real blob removal always uses Storage API.
begin;
insert into auth.users(id,email) values
 ('11111111-1111-4111-8111-111111111178','quota-one@example.com'),
 ('22222222-2222-4222-8222-222222222278','quota-two@example.com');
insert into private.content_acceptances(user_id,version)
select id,'1.0' from auth.users where email in ('quota-one@example.com','quota-two@example.com');
set local request.jwt.claim.sub='11111111-1111-4111-8111-111111111178';
select pg_temp.test_photo_upload(auth.uid(),repeat('a',32)||'.jpg');
select pg_temp.test_photo_upload(auth.uid(),repeat('b',32)||'.jpg');
select pg_temp.test_photo_upload(auth.uid(),repeat('c',32)||'.jpg');
update public.profiles set photo_path=repeat('a',32)||'.jpg' where id=auth.uid();
do $$ begin
 begin perform public.reserve_profile_photo(auth.uid(),'jpg'); raise exception 'Fourth reservation accepted';
 exception when raise_exception then if sqlerrm not like 'PROFILE_PHOTO_QUOTA%' then raise; end if; end;
 begin perform public.claim_unused_profile_photo(auth.uid(),repeat('a',32)||'.jpg'); raise exception 'Active photo claimed';
 exception when check_violation then null; end;
end; $$;
set local role authenticated;
do $$ begin
 begin perform public.reserve_profile_photo(auth.uid(),'jpg'); raise exception 'Client reserved privileged upload'; exception when insufficient_privilege then null; end;
 begin perform public.finish_profile_photo_cleanup(auth.uid(),array[repeat('a',32)||'.jpg']); raise exception 'Client freed quota'; exception when insufficient_privilege then null; end;
 begin insert into storage.objects(bucket_id,name,owner_id) values('profile-photos-v2',repeat('d',32)||'.jpg',auth.uid()::text); raise exception 'Direct/signed/copy upload policy open'; exception when insufficient_privilege then null; end;
 delete from storage.objects where name=repeat('a',32)||'.jpg';
 if not exists(select 1 from storage.objects where name=repeat('a',32)||'.jpg') then raise exception 'Client deleted active photo'; end if;
end; $$;
reset role;
select public.claim_unused_profile_photo(auth.uid(),repeat('b',32)||'.jpg');
do $$ begin
 begin perform public.finish_profile_photo_cleanup(auth.uid(),array[repeat('b',32)||'.jpg']); raise exception 'Quota freed before Storage removal'; exception when check_violation then null; end;
 begin update public.profiles set photo_path=repeat('b',32)||'.jpg' where id=auth.uid(); raise exception 'Claimed photo activated'; exception when check_violation then null; end;
end; $$;
-- Model completed Storage API metadata removal only inside this rollback fixture.
delete from storage.objects where name=repeat('b',32)||'.jpg';
select public.finish_profile_photo_cleanup(auth.uid(),array[repeat('b',32)||'.jpg']);
select public.reserve_profile_photo(auth.uid(),'png');
do $$ begin
 begin perform * from public.claim_profile_photo_cleanup(auth.uid(),true); raise exception 'Deletion raced an in-flight upload'; exception when check_violation then null; end;
end; $$;
update private.profile_photo_allocations set created_at=now()-interval '2 days' where user_id=auth.uid() and state='reserved';
select * from public.claim_profile_photo_cleanup(auth.uid(),true);
do $$ begin
 begin perform public.reserve_profile_photo(auth.uid(),'jpg'); raise exception 'Upload after deletion fence'; exception when raise_exception then if sqlerrm not like 'PROFILE_PHOTO_QUOTA%' then raise; end if; end;
end; $$;
delete from storage.objects where name in(select name from private.profile_photo_allocations where user_id=auth.uid());
select public.finish_profile_photo_cleanup(auth.uid(),array(select name from private.profile_photo_cleanup where user_id=auth.uid()));
do $$ begin
 if (select object_count from private.profile_photo_accounts where user_id=auth.uid())<>0 then raise exception 'Counter drift'; end if;
end; $$;
delete from auth.users where id=auth.uid();
do $$ begin
 begin perform public.reserve_profile_photo(auth.uid(),'jpg'); raise exception 'Deleted identity uploaded'; exception when check_violation or foreign_key_violation then null; end;
end; $$;
rollback;
