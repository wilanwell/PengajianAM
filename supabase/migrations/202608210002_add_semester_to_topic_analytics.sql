begin;

-- =========================================================
-- SEMESTER-AWARE TOPIC ANALYTICS
-- =========================================================

create or replace function
public.get_my_topic_analytics()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_user_id uuid;
  v_performances jsonb;
begin
  v_user_id := auth.uid();

  if v_user_id is null then
    raise exception using
      errcode = '42501',
      message = 'Authentication required.';
  end if;

  with topic_performances as (
    select
      attempt.topic_id,
      attempt.topic_code,
      attempt.topic_title,

      topic.semester,

      count(*)::integer
        as attempt_count,

      coalesce(
        sum(attempt.question_count),
        0
      )::integer
        as total_questions,

      coalesce(
        sum(attempt.correct_answers),
        0
      )::integer
        as total_correct_answers,

      coalesce(
        max(
          case
            when attempt.question_count > 0 then
              round(
                (
                  attempt.correct_answers::numeric
                  /
                  attempt.question_count::numeric
                ) * 100,
                2
              )

            else
              0
          end
        ),
        0
      )::numeric
        as best_score,

      coalesce(
        sum(attempt.earned_xp),
        0
      )::integer
        as total_earned_xp,

      case
        when sum(attempt.question_count) > 0 then
          (
            sum(attempt.correct_answers)::numeric
            /
            sum(attempt.question_count)::numeric
          ) * 100

        else
          0
      end
        as average_score

    from public.quiz_attempts
      as attempt

    join public.topics
      as topic
      on topic.id = attempt.topic_id

    where attempt.user_id = v_user_id

    group by
      attempt.topic_id,
      attempt.topic_code,
      attempt.topic_title,
      topic.semester
  )

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'topicId',
        performance.topic_id,

        'topicCode',
        performance.topic_code,

        'topicTitle',
        performance.topic_title,

        'semester',
        performance.semester,

        'attemptCount',
        performance.attempt_count,

        'totalQuestions',
        performance.total_questions,

        'totalCorrectAnswers',
        performance.total_correct_answers,

        'bestScore',
        performance.best_score,

        'totalEarnedXp',
        performance.total_earned_xp
      )
      order by
        performance.average_score desc,
        performance.attempt_count desc,
        performance.topic_title asc
    ),
    '[]'::jsonb
  )
  into v_performances
  from topic_performances
    as performance;

  return jsonb_build_object(
    'generatedAt',
    now(),

    'performances',
    v_performances
  );
end;
$$;


revoke execute
on function public.get_my_topic_analytics()
from public, anon, authenticated;


grant execute
on function public.get_my_topic_analytics()
to authenticated;


commit;
