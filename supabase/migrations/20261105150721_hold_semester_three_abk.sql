begin;

update public.questions
set is_active = false
where is_active and topic_id = 'topic-s3-06';

update public.topics
set is_active = false
where id = 'topic-s3-06' and semester = 3;

commit;
