begin;

update public.questions
set is_active = false
where topic_id = 'topic-s2-03' and is_active;

update public.topics
set is_active = false
where id = 'topic-s2-03' and semester = 2;

commit;
