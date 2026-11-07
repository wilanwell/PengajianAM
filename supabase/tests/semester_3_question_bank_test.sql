-- Run against the seeded project. All synthetic sessions, history and Auth rows
-- are rolled back; no email is sent and no existing user's progress is changed.
begin;
set local statement_timeout = '45s';

insert into auth.users(id,email,email_confirmed_at,raw_user_meta_data)
values ('74260000-0000-4000-8000-000000000001',
        'semester3-bank-check@example.invalid', now(),
        '{"display_name":"Semakan S3"}');
select set_config('request.jwt.claim.sub',
                  '74260000-0000-4000-8000-000000000001',true);
set local role authenticated;

do $test$
declare
  t text;
  n integer;
  m text;
  payload jsonb;
  result jsonb;
  answers jsonb;
  runs jsonb := '[]'::jsonb;
  topics jsonb;
begin
  topics := public.get_my_topics_with_progress();
  assert (select count(*)=5 from jsonb_array_elements(topics->'topics') x
          where (x->>'semester')::integer=3), 'Unexpected active topic count';
  assert not exists (
    select * from (values ('topic-s3-01',20),('topic-s3-02',24),('topic-s3-03',20),('topic-s3-04',20),('topic-s3-05',20)) as expected(id,n)
    except select x->>'id',(x->>'questionCount')::integer
           from jsonb_array_elements(topics->'topics') x where (x->>'semester')::integer=3
  ), 'Authenticated quiz topic counts do not match the reviewed catalogue';
  foreach t in array array['topic-s3-01','topic-s3-02','topic-s3-03','topic-s3-04','topic-s3-05'] loop
    foreach n in array array[10,20] loop
      foreach m in array array['practice','exam'] loop
        payload := public.start_quiz_v2(t,n,m);
        assert payload->>'topicId'=t and (payload->>'questionCount')::integer=n,
               'Session must match the requested topic/count';
        assert jsonb_array_length(payload->'questions')=n,
               'Session must contain the requested number of questions';
        assert (select count(distinct x->>'id')=n
                from jsonb_array_elements(payload->'questions') x),
               'Session must have unique questions';
        assert not exists (
          select 1 from jsonb_array_elements(payload->'questions') x
          where x ? 'correctOptionIndex' or x ? 'explanation'
             or jsonb_array_length(x->'options')<>4
        ), 'Start session must hide answers and provide four options';
        select jsonb_agg(jsonb_build_object('question_id',x->>'id',
                                         'selected_option_index',0))
        into answers from jsonb_array_elements(payload->'questions') x;
        result := public.submit_quiz_attempt_v2((payload->>'sessionId')::uuid,answers);
        assert (result->>'answeredQuestions')::integer=n
           and (result->>'questionCount')::integer=n
           and jsonb_array_length(result->'questions')=n,
               'Submission must score all requested questions';
        assert not exists (
          select 1 from jsonb_array_elements(result->'questions') x
          where nullif(trim(x->>'explanation'),'') is null
             or not ((x->>'correctOptionIndex')::integer between 0 and 3)
        ), 'Results must include a valid answer and explanation';
        runs := runs || jsonb_build_array(jsonb_build_object(
          'sessionId',payload->>'sessionId','topicId',t,'mode',m,
          'questionCount',n,'correctAnswers',(result->>'correctAnswers')::integer));
      end loop;
    end loop;
  end loop;
  perform set_config('s3.test_runs',runs::text,true);
end $test$;
reset role;

do $verify$
declare r jsonb; expected integer;
begin
  for r in select value from jsonb_array_elements(current_setting('s3.test_runs')::jsonb) loop
    select count(*) into expected
    from private.quiz_session_items i
    join private.question_answers a on a.question_id=i.question_id
    where i.session_id=(r->>'sessionId')::uuid
      and i.option_order[1]=a.correct_option_index;
    assert expected=(r->>'correctAnswers')::integer,
           'Server score must follow the canonical answer after option shuffling';
  end loop;
  assert (select count(*)=20 from public.quiz_attempts
          where user_id='74260000-0000-4000-8000-000000000001'),
         'All 20 topic/count/mode combinations must save history';
  assert (select count(*)=300 from public.quiz_attempt_items i
          join public.quiz_attempts a on a.id=i.attempt_id
          where a.user_id='74260000-0000-4000-8000-000000000001'),
         'All 300 test responses must save history items';
  assert not has_table_privilege('authenticated','private.question_answers','SELECT'),
         'Canonical answers must remain private';
  assert not has_table_privilege('anon','private.question_answers','SELECT'),
         'Anonymous callers must not read answers';
end $verify$;
select jsonb_build_object('status','PASS','sessions',20,'scoredResponses',300,
                          'rolledBack',true,'runs',current_setting('s3.test_runs')::jsonb)
       as semester3_integration_checks;
rollback;
