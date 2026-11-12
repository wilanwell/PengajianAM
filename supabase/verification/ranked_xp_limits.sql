-- Verifies 20261112090000_limit_ranked_xp_and_request_flooding.sql.
-- Run AFTER the migration, in the SQL Editor. Everything is rolled back: no
-- data is changed. Each row of the result should say PASS.
begin;

create temp table t_results(check_name text, outcome text) on commit drop;

do $$
declare
  v_src public.quiz_attempts%rowtype;
  v_user uuid;
  v_id uuid;
  v_xp integer;
  v_failed boolean;
begin
  -- Borrow an existing learner and topic; all rows below are rolled back.
  select * into v_src from public.quiz_attempts where session_source = 'standard' limit 1;
  v_user := v_src.user_id;
  -- Start the day empty for this learner so the cap test is exact.
  delete from public.quiz_attempts
  where user_id = v_user and session_source = 'standard'
    and completed_at >= date_trunc('day', now() at time zone 'Asia/Kuala_Lumpur') at time zone 'Asia/Kuala_Lumpur';

  -- 1. Bot: 20 questions answered in 10 seconds earns no ranked XP.
  v_id := gen_random_uuid();
  insert into public.quiz_attempts(id, user_id, topic_id, topic_code, topic_title, mode, session_source,
    question_count, correct_answers, answered_questions, elapsed_seconds, earned_xp, auto_submitted,
    completed_at, is_guest_import)
  values (v_id, v_user, v_src.topic_id, v_src.topic_code, v_src.topic_title, 'practice', 'standard',
    20, 0, 0, 10, 0, false, now(), false);
  update public.quiz_attempts set earned_xp = 270 where id = v_id returning earned_xp into v_xp;
  insert into t_results values ('bot pace (0.5 s/question) earns 0 ranked XP',
    case when v_xp = 0 then 'PASS' else 'FAIL: ' || v_xp end);

  -- 2. Learner pace: 20 questions in 8 minutes keeps full XP.
  v_id := gen_random_uuid();
  insert into public.quiz_attempts(id, user_id, topic_id, topic_code, topic_title, mode, session_source,
    question_count, correct_answers, answered_questions, elapsed_seconds, earned_xp, auto_submitted,
    completed_at, is_guest_import)
  values (v_id, v_user, v_src.topic_id, v_src.topic_code, v_src.topic_title, 'practice', 'standard',
    20, 0, 0, 480, 0, false, now(), false);
  update public.quiz_attempts set earned_xp = 270 where id = v_id returning earned_xp into v_xp;
  insert into t_results values ('learner pace keeps full XP',
    case when v_xp = 270 then 'PASS' else 'FAIL: ' || v_xp end);

  -- 3. Daily cap: 20 more learner-paced perfect quizzes stop at 4,000.
  for i in 1..20 loop
    v_id := gen_random_uuid();
    insert into public.quiz_attempts(id, user_id, topic_id, topic_code, topic_title, mode, session_source,
      question_count, correct_answers, answered_questions, elapsed_seconds, earned_xp, auto_submitted,
      completed_at, is_guest_import)
    values (v_id, v_user, v_src.topic_id, v_src.topic_code, v_src.topic_title, 'practice', 'standard',
      20, 0, 0, 480, 0, false, now(), false);
    update public.quiz_attempts set earned_xp = 270 where id = v_id returning earned_xp into v_xp;
  end loop;
  insert into t_results
  select 'ranked XP today is capped at 4,000',
    case when sum(earned_xp) = 4000 then 'PASS' else 'FAIL: ' || sum(earned_xp) end
  from public.quiz_attempts
  where user_id = v_user and session_source = 'standard'
    and completed_at >= date_trunc('day', now() at time zone 'Asia/Kuala_Lumpur') at time zone 'Asia/Kuala_Lumpur';

  -- 4. All three limit triggers are installed.
  insert into t_results values ('limit triggers installed',
    case when (select count(*) from pg_trigger where tgname in
      ('limit_ranked_quiz_xp', 'limit_quiz_session_rate', 'limit_guest_learning_receipts')) = 3
    then 'PASS' else 'FAIL' end);

  -- 5. Session flooding: the 61st session within an hour is refused.
  v_failed := false;
  begin
    for i in 1..61 loop
      insert into private.quiz_sessions(user_id, topic_id, mode, question_count, expires_at)
      values (v_user, v_src.topic_id, 'practice', 5, now() + interval '2 hours');
    end loop;
  exception when others then
    v_failed := sqlerrm like 'Too many quiz sessions%';
  end;
  insert into t_results values ('61st quiz session in an hour is refused',
    case when v_failed then 'PASS' else 'FAIL' end);
end $$;

select * from t_results;
rollback;
