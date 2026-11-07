begin;

update public.questions
set is_active = false
where is_active and topic_id in (
  select id from public.topics
  where id = 'topic-s2-02' and semester = 2 and title = 'Penyelidikan dan kerja kursus'
);

update public.topics
set is_active = false
where id = 'topic-s2-02' and semester = 2 and title = 'Penyelidikan dan kerja kursus';

commit;
