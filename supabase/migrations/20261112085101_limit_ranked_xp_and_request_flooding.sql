-- Security hardening from the 2026-11-12 penetration test.
--
-- 1. Ranked XP cheating. Answer keys are learnable (the offline guest catalogue
--    ships them, and every quiz review reveals them), and start/submit had no
--    pacing or volume limits, so a script could farm unlimited perfect quizzes
--    and own the leaderboard. Ranked XP (quiz_attempts.earned_xp, the only
--    source of weekly/monthly ranking) is now:
--      * 0 when a standard quiz is finished faster than 2 s per question
--        (elapsed_seconds is measured by the server, not the client);
--      * capped at 4,000 per Malaysian calendar day (busiest real learner so
--        far: 3,480).
--    The attempt itself is always kept for history and learning.
-- 2. Request flooding. At most 60 quiz sessions per user per rolling hour
--    (real peak: 2) and 2,000 imported guest attempts per account (real
--    peak: 2), so one account cannot fill the database.
begin;

create or replace function private.limit_ranked_quiz_xp()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_daily_cap constant integer := 4000;
  v_min_seconds_per_question constant numeric := 2;
  v_day_start timestamptz;
  v_used integer;
begin
  if new.session_source is distinct from 'standard'
     or new.is_guest_import
     or coalesce(new.earned_xp, 0) <= 0 then
    return new;
  end if;

  if coalesce(new.elapsed_seconds, 0)
       < coalesce(new.question_count, 0) * v_min_seconds_per_question then
    new.earned_xp := 0;
    return new;
  end if;

  v_day_start :=
    date_trunc('day', new.completed_at at time zone 'Asia/Kuala_Lumpur')
      at time zone 'Asia/Kuala_Lumpur';

  -- Serialise this user's ranked awards so concurrent submissions cannot both
  -- slip under the cap.
  perform pg_advisory_xact_lock(hashtextextended('ranked-xp:' || new.user_id::text, 0));

  select coalesce(sum(a.earned_xp), 0)
  into v_used
  from public.quiz_attempts a
  where a.user_id = new.user_id
    and a.id <> new.id
    and a.session_source = 'standard'
    and a.completed_at >= v_day_start
    and a.completed_at < v_day_start + interval '1 day';

  new.earned_xp := greatest(0, least(new.earned_xp, v_daily_cap - v_used));
  return new;
end;
$$;

revoke all on function private.limit_ranked_quiz_xp() from public, anon, authenticated;

drop trigger if exists limit_ranked_quiz_xp on public.quiz_attempts;
create trigger limit_ranked_quiz_xp
before insert or update of earned_xp on public.quiz_attempts
for each row execute function private.limit_ranked_quiz_xp();

create or replace function private.limit_quiz_session_rate()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform pg_advisory_xact_lock(hashtextextended('quiz-sessions:' || new.user_id::text, 0));
  if (select count(*) from private.quiz_sessions
      where user_id = new.user_id
        and created_at > now() - interval '1 hour') >= 60 then
    raise exception using
      errcode = 'P0001',
      message = 'Too many quiz sessions. Please wait a while and try again.';
  end if;
  return new;
end;
$$;

revoke all on function private.limit_quiz_session_rate() from public, anon, authenticated;

drop trigger if exists limit_quiz_session_rate on private.quiz_sessions;
create trigger limit_quiz_session_rate
before insert on private.quiz_sessions
for each row execute function private.limit_quiz_session_rate();

create or replace function private.limit_guest_learning_receipts()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select count(*) from private.guest_learning_receipts
      where user_id = new.user_id) >= 2000 then
    raise exception using
      errcode = 'P0001',
      message = 'Guest learning import limit reached for this account.';
  end if;
  return new;
end;
$$;

revoke all on function private.limit_guest_learning_receipts() from public, anon, authenticated;

drop trigger if exists limit_guest_learning_receipts on private.guest_learning_receipts;
create trigger limit_guest_learning_receipts
before insert on private.guest_learning_receipts
for each row execute function private.limit_guest_learning_receipts();

commit;
