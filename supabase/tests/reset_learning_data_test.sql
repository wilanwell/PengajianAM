-- Run after migrations. All fixtures and changes are rolled back.
begin;

insert into auth.users (id, email, raw_user_meta_data) values
  ('11111111-1111-4111-8111-111111111161', 'profile-edit-test@example.com',
   '{"display_name":"Aina"}'),
  ('22222222-2222-4222-8222-222222222261', 'profile-other-test@example.com',
   '{"display_name":"Other User"}');

update public.user_progress
set total_xp = 1800, completed_quizzes = 8,
    total_correct_answers = 120, total_quiz_questions = 160,
    current_streak_days = 4, best_streak_days = 9,
    weekly_answered_questions = array[1,2,3,4,5,6,7]
where user_id = '11111111-1111-4111-8111-111111111161';

insert into public.quiz_attempts (
  id, user_id, topic_id, topic_code, topic_title, mode,
  question_count, correct_answers, answered_questions, earned_xp
)
select 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa61',
       '11111111-1111-4111-8111-111111111161',
       id, code, title, 'practice', 1, 0, 1, 20
from public.topics
where exists (select 1 from public.questions q where q.topic_id = topics.id)
order by code limit 1;

-- The normal answer trigger also creates a real Mistake Book record.
insert into public.quiz_attempt_items (
  attempt_id, question_id, question_order, question_snapshot,
  selected_option_index, correct_option_index, is_correct
)
select attempt.id, q.id, 1,
       jsonb_build_object('questionText', q.question_text, 'options', q.options),
       (answer.correct_option_index + 1) % jsonb_array_length(q.options),
       answer.correct_option_index, false
from public.questions q
join private.question_answers answer on answer.question_id = q.id
join public.quiz_attempts attempt on attempt.topic_id = q.topic_id
where attempt.id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa61'
order by q.id limit 1;

insert into private.quiz_sessions (id, user_id, topic_id, mode, question_count)
select 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbb61', user_id, topic_id, 'practice', 1
from public.quiz_attempts
where id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa61';

insert into private.quiz_session_items (session_id, question_id, question_order, option_order)
select 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbb61', question_id, 1, array[0,1,2,3]
from public.quiz_attempt_items
where attempt_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa61';


update public.profiles set semester_label='Semester 2',school='SMK Contoh',stpm_year=2027,
 leaderboard_opt_in=true,leaderboard_consent_at=now(),leaderboard_consent_version='1.1'
where id='11111111-1111-4111-8111-111111111161';
set local request.jwt.claim.sub='11111111-1111-4111-8111-111111111161';
set local role authenticated;
select public.reset_my_learning_data();
reset role;
do $$ begin
 if exists(select 1 from public.mistake_book_items where user_id=auth.uid()) then raise exception 'Mistake Book survived reset'; end if;
 if exists(select 1 from public.quiz_attempts where user_id=auth.uid()) then raise exception 'Attempts survived reset'; end if;
 if not exists(select 1 from public.user_progress where user_id=auth.uid() and total_xp=0 and completed_quizzes=0) then raise exception 'Progress not reset'; end if;
 if not exists(select 1 from public.profiles where id=auth.uid() and semester_label='Semester 2' and school='SMK Contoh' and stpm_year=2027 and leaderboard_opt_in=true) then raise exception 'Reset changed profile metadata or privacy choice'; end if;
end; $$;
reset role;
do $$ begin
 if exists(select 1 from private.quiz_sessions where user_id=auth.uid()) then raise exception 'Sessions survived reset'; end if;
 if not exists(select 1 from public.profiles where id='22222222-2222-4222-8222-222222222261' and display_name='Other User') then raise exception 'Other account changed'; end if;
end; $$;
rollback;
select 'PASS: reset clears mistakes, answers, sessions and progress, preserving profile metadata/privacy and other accounts' as result;
