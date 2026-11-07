-- Applied to production on 2026-11-07 (recorded as version 20261107105029).
-- Quiz sessions expire two hours after creation. Keep them for 30 more days
-- (support and debugging), then delete them; their items cascade. Submitted
-- results live in public.quiz_attempts and are not affected.
create extension if not exists pg_cron;

create or replace function private.cleanup_expired_quiz_sessions()
returns integer
language sql
security definer
set search_path = ''
as $$
  with deleted as (
    delete from private.quiz_sessions
    where expires_at < now() - interval '30 days'
    returning 1
  )
  select count(*)::integer from deleted;
$$;

revoke all on function private.cleanup_expired_quiz_sessions() from public, anon, authenticated;

-- Daily at 03:17 UTC. Re-running this migration updates the same named job.
select cron.schedule(
  'cleanup-expired-quiz-sessions',
  '17 3 * * *',
  $$select private.cleanup_expired_quiz_sessions()$$
);
