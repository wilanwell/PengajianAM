-- Temporarily hide S1-01 Kemahiran Insaniah, as was done for S2-03.
--
-- Inactive topics and questions are left out of topic lists and new quizzes.
-- Nothing is deleted: past attempts, XP and history stay, and Mistake Book
-- items for these questions show as archived. Guest imports still accept
-- them. To restore, set is_active back to true for the same rows and remove
-- the id from HELD_TOPIC_IDS in tools/build_guest_catalog.py.
begin;

update public.questions
set is_active = false
where topic_id = 'topic-s1-01' and is_active;

update public.topics
set is_active = false
where id = 'topic-s1-01' and semester = 1;

commit;
