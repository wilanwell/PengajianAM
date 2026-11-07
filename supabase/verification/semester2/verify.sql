select jsonb_build_object(
'questionCount',(select count(*) from public.questions),
'topicCount',(select count(*) from public.topics),
'answerCount',(select count(*) from private.question_answers),
'semester2Topics',(select count(*) from public.topics where semester=2 and is_active),
'semester2Questions',(select count(*) from public.questions where topic_id='topic-s2-01' and is_active),
'semester2AnswerKeys',(select count(*) from private.question_answers a join public.questions q on q.id=a.question_id where q.topic_id='topic-s2-01'),
'previousQuestionHash',(select md5(coalesce(string_agg(to_jsonb(q)::text,'|' order by q.id),'')) from public.questions q where q.topic_id<>'topic-s2-01'),
'previousAnswerHash',(select md5(coalesce(string_agg(to_jsonb(a)::text,'|' order by a.question_id),'')) from private.question_answers a where a.question_id not like 's2-01-q%'),
'previousTopicHash',(select md5(coalesce(string_agg(to_jsonb(t)::text,'|' order by t.id),'')) from public.topics t where t.id<>'topic-s2-01'),
'profiles',(select count(*) from public.profiles),
'attempts',(select count(*) from public.quiz_attempts),
'attemptItems',(select count(*) from public.quiz_attempt_items),
'syntheticUsers',(select count(*) from auth.users where id='74262000-0000-4000-8000-000000000001'),
'syntheticAttempts',(select count(*) from public.quiz_attempts where user_id='74262000-0000-4000-8000-000000000001'),
'answersPrivate',not has_table_privilege('anon','private.question_answers','SELECT') and not has_table_privilege('authenticated','private.question_answers','SELECT')
) as bank_verification;