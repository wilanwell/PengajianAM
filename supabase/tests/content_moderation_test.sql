-- Synthetic fixture metadata only; this never removes real Storage blobs.
begin;
insert into auth.users(id,email) values
 ('10000000-0000-4000-8000-000000000091','safety-viewer@example.com'),
 ('20000000-0000-4000-8000-000000000092','safety-target@example.com'),
 ('30000000-0000-4000-8000-000000000093','safety-moderator@example.com'),
 ('40000000-0000-4000-8000-000000000094','safety-outsider@example.com');
set local request.jwt.claim.sub='20000000-0000-4000-8000-000000000092';
set local role authenticated;
do $$ begin
 begin
  insert into storage.objects(bucket_id,name,owner_id) values('profile-photos-v2',repeat('9',32)||'.jpg',auth.uid()::text);
  raise exception 'Upload without policy accepted';
 exception when check_violation or insufficient_privilege then null; end;
 perform public.accept_profile_content_policy('1.0');
 perform pg_temp.test_photo_upload(auth.uid(),repeat('9',32)||'.jpg');
 update public.profiles set photo_path=repeat('9',32)||'.jpg' where id=auth.uid();
 perform public.set_my_leaderboard_participation(true,'1.1');
end; $$;
reset role;
insert into private.content_moderators(user_id) values('30000000-0000-4000-8000-000000000093');
set local request.jwt.claim.sub='10000000-0000-4000-8000-000000000091';
set local role authenticated;
do $$ declare snap jsonb; entry jsonb; rid uuid; bid uuid; begin
 snap:=public.get_leaderboard_v2('weekly',100);
 select e into entry from jsonb_array_elements(snap->'entries') e where e->>'photoPath'=repeat('9',32)||'.jpg';
 if entry is null then raise exception 'Target missing'; end if;
 perform set_config('test.entry',entry->>'entryId',true);
 perform set_config('test.start',snap->>'periodStartsAt',true);
 if public.is_content_moderator() then raise exception 'Ordinary user became moderator'; end if;
 begin perform public.get_content_reports(false); raise exception 'Report queue leaked';
 exception when insufficient_privilege then null; end;
 begin perform public.review_content_report(gen_random_uuid(),'restrict_photos','forged action'); raise exception 'Unauthorized action accepted';
 exception when insufficient_privilege then null; end;
 begin perform public.report_leaderboard_content(repeat('0',32),'weekly',(snap->>'periodStartsAt')::timestamptz,null,'other',''); raise exception 'Forged target accepted';
 exception when invalid_parameter_value then null; end;
 begin perform public.report_leaderboard_content(entry->>'entryId','weekly',(snap->>'periodStartsAt')::timestamptz,repeat('8',32)||'.jpg','other',''); raise exception 'Forged photo accepted';
 exception when invalid_parameter_value then null; end;
 rid:=public.report_leaderboard_content(entry->>'entryId','weekly',(snap->>'periodStartsAt')::timestamptz,entry->>'photoPath','hate','Synthetic safety test');
 if rid<>public.report_leaderboard_content(entry->>'entryId','weekly',(snap->>'periodStartsAt')::timestamptz,entry->>'photoPath','hate','duplicate') then raise exception 'Duplicate report created'; end if;
 perform set_config('test.report',rid::text,true);
 perform public.block_leaderboard_user(entry->>'entryId','weekly',(snap->>'periodStartsAt')::timestamptz);
 if jsonb_array_length(public.get_leaderboard_v2('weekly',100)->'entries')<>0 then raise exception 'Block did not filter ranking'; end if;
 if exists(select 1 from storage.objects where name=repeat('9',32)||'.jpg') then raise exception 'Blocked photo still readable'; end if;
 bid:=(public.get_blocked_leaderboard_users()->0->>'id')::uuid;
 perform set_config('test.block',bid::text,true);
end; $$;
set local request.jwt.claim.sub='20000000-0000-4000-8000-000000000092';
do $$ begin
 -- Target still sees their own entry; blocking does not delete XP or profile.
 if jsonb_array_length(public.get_leaderboard_v2('monthly',100)->'entries')<>1 then raise exception 'Unexpected monthly own ranking'; end if;
 perform public.unblock_leaderboard_user(current_setting('test.block')::uuid);
end; $$;
set local request.jwt.claim.sub='10000000-0000-4000-8000-000000000091';
do $$ begin
 if jsonb_array_length(public.get_blocked_leaderboard_users())<>1 then raise exception 'Other account removed block'; end if;
 perform public.unblock_leaderboard_user(current_setting('test.block')::uuid);
 if jsonb_array_length(public.get_leaderboard_v2('weekly',100)->'entries')<>1 then raise exception 'Unblock did not restore ranking'; end if;
end; $$;
set local request.jwt.claim.sub='30000000-0000-4000-8000-000000000093';
do $$ declare queue jsonb; begin
 queue:=public.get_content_reports(false);
 if jsonb_array_length(queue)<>1 or queue::text like '%reporter_id%' or queue::text like '%target_id%' then raise exception 'Invalid moderator queue projection'; end if;
 perform public.review_content_report(current_setting('test.report')::uuid,'restrict_photos','Confirmed fixture violation');
 if not exists(select 1 from storage.objects where name=repeat('9',32)||'.jpg') then raise exception 'Moderator lost reported photo evidence access'; end if;
end; $$;
set local request.jwt.claim.sub='20000000-0000-4000-8000-000000000092';
do $$ begin
 if (select photo_path from public.profiles where id=auth.uid()) is not null then raise exception 'Moderated photo still active'; end if;
 begin update public.profiles set photo_path=repeat('9',32)||'.jpg' where id=auth.uid(); raise exception 'Moderated photo reused'; exception when check_violation or insufficient_privilege then null; end;
 begin perform pg_temp.test_photo_upload(auth.uid(),repeat('8',32)||'.jpg'); raise exception 'Restricted user uploaded'; exception when check_violation or insufficient_privilege then null; end;
end; $$;
set local request.jwt.claim.sub='10000000-0000-4000-8000-000000000091';
do $$ begin
 if exists(select 1 from storage.objects where name=repeat('9',32)||'.jpg') then raise exception 'Moderated photo leaked to ordinary user'; end if;
 if public.get_leaderboard_v2('weekly',100)::text like '%'||repeat('9',32)||'%' then raise exception 'Moderated path leaked'; end if;
end; $$;
set local request.jwt.claim.sub='30000000-0000-4000-8000-000000000093';
select public.review_content_report(current_setting('test.report')::uuid,'restore_photos','Appeal approved in fixture');
set local request.jwt.claim.sub='20000000-0000-4000-8000-000000000092';
select pg_temp.test_photo_upload(auth.uid(),repeat('8',32)||'.jpg');
update public.profiles set photo_path=repeat('8',32)||'.jpg' where id=auth.uid();
reset role;
do $$ begin
 if (select count(*) from private.content_moderation_actions where report_id=current_setting('test.report')::uuid)<>2 then raise exception 'Missing audit log'; end if;
 if has_table_privilege('authenticated','private.content_reports','select') then raise exception 'Reports directly exposed'; end if;
 if has_function_privilege('anon','public.review_content_report(uuid,text,text)','execute') then raise exception 'Anonymous review exposed'; end if;
end; $$;
rollback;
