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

create temporary view profile_test_learning_snapshot as
  select 'progress' as kind, to_jsonb(t) as row_data from public.user_progress t
    where user_id = '11111111-1111-4111-8111-111111111161'
  union all
  select 'attempt', to_jsonb(t) from public.quiz_attempts t
    where user_id = '11111111-1111-4111-8111-111111111161'
  union all
  select 'answer', to_jsonb(t) from public.quiz_attempt_items t
    where attempt_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa61'
  union all
  select 'mistake', to_jsonb(t) from public.mistake_book_items t
    where user_id = '11111111-1111-4111-8111-111111111161'
  union all
  select 'session', to_jsonb(t) from private.quiz_sessions t
    where user_id = '11111111-1111-4111-8111-111111111161'
  union all
  select 'session_item', to_jsonb(t) from private.quiz_session_items t
    where session_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbb61';

create temporary table profile_test_learning_before on commit drop as
select * from profile_test_learning_snapshot;

do $$
begin
  if (select count(*) from profile_test_learning_before) <> 6 then
    raise exception 'Fixtures must contain progress, attempt, answer, mistake, session and session item.';
  end if;
end $$;

set local request.jwt.claim.sub = '11111111-1111-4111-8111-111111111161';
set local request.jwt.claims = '{"sub":"11111111-1111-4111-8111-111111111161","role":"authenticated"}';
set local role authenticated;

update public.profiles
set display_name = 'Aina Najwa', avatar_id = 'book',
    semester_label = 'Semester 2', school = 'SMK Contoh', stpm_year = 2027
where id = '11111111-1111-4111-8111-111111111161';

do $$
declare affected integer;
begin
  if not exists (select 1 from public.profiles
    where id = auth.uid() and display_name = 'Aina Najwa'
      and avatar_id = 'book' and semester_label = 'Semester 2'
      and school = 'SMK Contoh' and stpm_year = 2027) then
    raise exception 'Profile fields were not persisted.';
  end if;

  update public.profiles set school = 'Not allowed'
  where id = '22222222-2222-4222-8222-222222222261';
  get diagnostics affected = row_count;
  if affected <> 0 then raise exception 'RLS allowed updating another user.'; end if;

  begin
    update public.profiles set avatar_id = 'unknown' where id = auth.uid();
    raise exception 'Invalid avatar was accepted.';
  exception when check_violation then null;
  end;
  begin
    update public.profiles set stpm_year = 1999 where id = auth.uid();
    raise exception 'Invalid STPM year was accepted.';
  exception when check_violation then null;
  end;
  begin
    update public.profiles set school = '' where id = auth.uid();
    raise exception 'Empty school must be stored as null.';
  exception when check_violation then null;
  end;
end $$;

reset role;
do $$
begin
  if exists (
    (select * from profile_test_learning_snapshot except all select * from profile_test_learning_before)
    union all
    (select * from profile_test_learning_before except all select * from profile_test_learning_snapshot)
  ) then raise exception 'Changing semester modified learning history.'; end if;
end $$;

set local role authenticated;
update public.profiles
set semester_label = 'Semester 1', school = null, stpm_year = null
where id = auth.uid();

do $$
begin
  if not exists (select 1 from public.profiles where id = auth.uid()
    and semester_label = 'Semester 1' and school is null and stpm_year is null) then
    raise exception 'Semester round trip or optional-field clearing failed.';
  end if;
end $$;

reset role;
do $$
begin
  if exists (
    (select * from profile_test_learning_snapshot except all select * from profile_test_learning_before)
    union all
    (select * from profile_test_learning_before except all select * from profile_test_learning_snapshot)
  ) then raise exception 'Semester round trip modified learning history.'; end if;
end $$;

select 'PASS: profile persistence, RLS, constraints and learning-history retention' as result;
rollback;
