-- Execute after the guest migration, inside a transaction that is rolled back.
-- Synthetic Auth rows are never committed and no email is sent.
insert into auth.users(id,email,email_confirmed_at,raw_user_meta_data)
values('74100000-0000-4000-8000-000000000001','guest-import-a@example.invalid',now(),'{"display_name":"Import test A"}'),
      ('74100000-0000-4000-8000-000000000002','guest-import-b@example.invalid',now(),'{"display_name":"Import test B"}');

select set_config('guest.test_payload',jsonb_build_array(jsonb_build_object(
 'id','74100000-0000-4000-8000-000000000011','completedAt',now()-interval '2 hours',
 'earnedXp',999999,'result',jsonb_build_object('topicId','topic-s1-01','mode','practice','sessionSource','standard',
 'correctAnswers',999,'earnedXp',999999,'elapsedTimeMilliseconds',2000,'autoSubmitted',false,
 'questions',(select jsonb_agg(jsonb_build_object('id',q.id,'options',q.options,'correctOptionIndex',99))
   from public.questions q where q.id in ('s1-01-q01','s1-01-q02')),
 'selectedAnswers',(select jsonb_object_agg(question_id,correct_option_index) from private.question_answers where question_id in ('s1-01-q01','s1-01-q02'))
 )))::text,true);

-- Retain an existing lifetime counter; import must add rather than replace.
update public.user_progress set total_xp=37,completed_quizzes=1,total_correct_answers=1,total_quiz_questions=1
where user_id='74100000-0000-4000-8000-000000000001';

set local role authenticated;
select set_config('request.jwt.claim.sub','74100000-0000-4000-8000-000000000001',true);
do $$ declare result jsonb; begin
 result:=public.import_my_guest_learning('74100000-0000-4000-8000-000000000001',current_setting('guest.test_payload')::jsonb);
 assert result->>'importedCount'='1','first import';
 result:=public.import_my_guest_learning('74100000-0000-4000-8000-000000000001',current_setting('guest.test_payload')::jsonb);
 assert result->>'importedCount'='0','retry is idempotent';
 begin
   perform public.import_my_guest_learning('74100000-0000-4000-8000-000000000002','[]');
   raise exception 'Owner mismatch was accepted';
 exception when insufficient_privilege then null; end;
end $$;
reset role;
do $$ begin
 assert (select total_xp=127 and completed_quizzes=2 and total_correct_answers=3 and total_quiz_questions=3
   from public.user_progress where user_id='74100000-0000-4000-8000-000000000001'),'existing progress preserved and canonical XP recalculated';
 assert (select correct_answers=2 and answered_questions=2 and earned_xp=0 and is_guest_import
   from public.quiz_attempts where id='74100000-0000-4000-8000-000000000011'),'untrusted scores ignored and competitive XP zero';
 assert not has_function_privilege('anon','public.import_my_guest_learning(uuid,jsonb)','EXECUTE'),'anonymous RPC denied';
 assert not has_table_privilege('authenticated','private.guest_learning_receipts','SELECT'),'receipts private';
 assert (select count(*)=2 from public.quiz_attempt_items where attempt_id='74100000-0000-4000-8000-000000000011'),'history items saved';
end $$;

-- A second account cannot reuse the first account's receipt IDs.
set local role authenticated;
select set_config('request.jwt.claim.sub','74100000-0000-4000-8000-000000000002',true);
do $$ begin
 begin
   perform public.import_my_guest_learning('74100000-0000-4000-8000-000000000002',current_setting('guest.test_payload')::jsonb);
   raise exception 'Cross-account receipt reuse accepted';
 exception when insufficient_privilege then null; end;
end $$;
reset role;

-- Wrong answers and a later review use the existing Mistake Book trigger.
do $$ declare batch jsonb; item jsonb; begin
 item:=(current_setting('guest.test_payload')::jsonb)->0;
 item:=jsonb_set(item,'{id}','"74100000-0000-4000-8000-000000000012"');
 item:=jsonb_set(item,'{completedAt}',to_jsonb(now()-interval '1 hour'));
 item:=jsonb_set(item,'{result,selectedAnswers}',(select jsonb_object_agg(question_id,(correct_option_index+1)%4)
   from private.question_answers where question_id in ('s1-01-q01','s1-01-q02')));
 batch:=jsonb_build_array(item);
 item:=(current_setting('guest.test_payload')::jsonb)->0;
 item:=jsonb_set(item,'{id}','"74100000-0000-4000-8000-000000000013"');
 item:=jsonb_set(item,'{completedAt}',to_jsonb(now()-interval '30 minutes'));
 item:=jsonb_set(item,'{result,sessionSource}','"mistake_review"');
 batch:=batch||jsonb_build_array(item);
 perform set_config('guest.test_review',batch::text,true);
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub','74100000-0000-4000-8000-000000000001',true);
select public.import_my_guest_learning('74100000-0000-4000-8000-000000000001',current_setting('guest.test_review')::jsonb);
reset role;
do $$ begin
 assert (select count(*)=2 from public.mistake_book_items where user_id='74100000-0000-4000-8000-000000000001' and status='mastered'),'mistakes and mastery transferred';
 assert (select total_xp=147 and completed_quizzes=3 from public.user_progress where user_id='74100000-0000-4000-8000-000000000001'),'review awards no XP';
end $$;

-- A malformed later record must roll back ALL records in the RPC call.
set local role authenticated;
select set_config('request.jwt.claim.sub','74100000-0000-4000-8000-000000000001',true);
do $$ declare first_record jsonb; bad_record jsonb; begin
 first_record:=jsonb_set((current_setting('guest.test_payload')::jsonb)->0,'{id}','"74100000-0000-4000-8000-000000000014"');
 bad_record:=jsonb_set(first_record,'{id}','"74100000-0000-4000-8000-000000000015"');
 bad_record:=jsonb_set(bad_record,'{result,selectedAnswers,s1-01-q01}','999');
 begin
   perform public.import_my_guest_learning('74100000-0000-4000-8000-000000000001',jsonb_build_array(first_record,bad_record));
   raise exception 'Invalid answer accepted';
 exception when invalid_parameter_value then null; end;
end $$;
reset role;
do $$ begin
 assert not exists(select 1 from private.guest_learning_receipts where guest_attempt_id in ('74100000-0000-4000-8000-000000000014','74100000-0000-4000-8000-000000000015')),'atomic rollback';
 assert not exists(select 1 from public.quiz_attempts where id='74100000-0000-4000-8000-000000000014'),'no partial attempts';
end $$;
set local role authenticated;
do $$ declare item jsonb; begin
 item:=jsonb_set((current_setting('guest.test_payload')::jsonb)->0,'{id}','"74100000-0000-4000-8000-000000000016"');
 item:=item||'{"hidden":true}'::jsonb;
 perform public.import_my_guest_learning('74100000-0000-4000-8000-000000000001',jsonb_build_array(item));
end $$;
reset role;
do $$ begin
 assert not exists(select 1 from public.quiz_attempts where id='74100000-0000-4000-8000-000000000016'),'deleted local history stays deleted';
 assert exists(select 1 from private.guest_learning_receipts where guest_attempt_id='74100000-0000-4000-8000-000000000016'),'deleted import retains idempotency receipt';
 assert (select total_xp=237 from public.user_progress where user_id='74100000-0000-4000-8000-000000000001'),'deleted history retains lifetime credit';
end $$;
select 'PASS: import, retry, canonical scoring, existing progress, private receipts, anon denial, owner binding, cross-account protection, mistake mastery, review XP, atomic rollback and deleted history' as guest_import_tests;
