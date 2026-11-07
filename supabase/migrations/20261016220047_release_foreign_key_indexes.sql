begin;
-- Cover the foreign-key lookups identified by the hosted Performance Advisor.
create index profile_photo_cleanup_user_id_idx on private.profile_photo_cleanup(user_id);
create index quiz_session_items_question_id_idx on private.quiz_session_items(question_id);
create index quiz_sessions_topic_id_idx on private.quiz_sessions(topic_id);
create index quiz_attempt_items_question_id_idx on public.quiz_attempt_items(question_id);
commit;
