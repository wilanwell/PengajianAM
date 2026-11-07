begin;

-- Receipt IDs survive history deletion, so retrying after a timeout or deleting
-- imported history cannot award private learning credit a second time.
create table private.guest_learning_receipts (
  guest_attempt_id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  imported_at timestamptz not null default now()
);
create index guest_learning_receipts_owner_idx on private.guest_learning_receipts(user_id);
alter table private.guest_learning_receipts enable row level security;
revoke all on private.guest_learning_receipts from public, anon, authenticated;

alter table public.quiz_attempts add column is_guest_import boolean not null default false;

create function public.import_my_guest_learning(p_owner_id uuid, p_attempts jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid := auth.uid();
  v_attempt jsonb;
  v_result jsonb;
  v_question jsonb;
  v_id uuid;
  v_owner uuid;
  v_topic public.topics%rowtype;
  v_bank record;
  v_source text;
  v_mode text;
  v_time timestamptz;
  v_selected integer;
  v_correct integer;
  v_answered integer;
  v_count integer;
  v_order integer;
  v_xp integer;
  v_added integer := 0;
  v_index integer;
begin
  if v_user is null or p_owner_id is distinct from v_user or not exists (
    select 1 from auth.users where id=v_user and email_confirmed_at is not null
  ) then
    raise insufficient_privilege using message='Confirmed account required.';
  end if;
  if p_attempts is null or jsonb_typeof(p_attempts)<>'array'
     or jsonb_array_length(p_attempts)>1000 or octet_length(p_attempts::text)>10000000 then
    raise invalid_parameter_value using message='Invalid guest learning batch.';
  end if;
  -- Same account imports and normal submissions serialize on the profile row.
  perform 1 from public.profiles where id=v_user for update;
  if not found then raise insufficient_privilege; end if;

  for v_attempt in select value from jsonb_array_elements(p_attempts)
    order by (value->>'completedAt')::timestamptz, value->>'id'
  loop
    v_id := (v_attempt->>'id')::uuid;
    if v_id is null then raise invalid_parameter_value; end if;
    insert into private.guest_learning_receipts(guest_attempt_id,user_id)
      values(v_id,v_user) on conflict do nothing;
    if not found then
      select user_id into v_owner from private.guest_learning_receipts where guest_attempt_id=v_id;
      if v_owner<>v_user then raise insufficient_privilege using message='Guest record belongs to another account.'; end if;
      continue;
    end if;
    v_result := v_attempt->'result';
    v_source := v_result->>'sessionSource';
    v_mode := v_result->>'mode';
    v_time := (v_attempt->>'completedAt')::timestamptz;
    if v_source is null or v_source not in ('standard','mistake_review')
      or v_mode is null or v_mode not in ('practice','exam') or v_time is null
      or v_time > now()+interval '5 minutes' or v_time < timestamptz '2026-01-01'
      or jsonb_typeof(v_result->'questions') is distinct from 'array'
      or jsonb_array_length(v_result->'questions') not between 1 and 100
      or jsonb_typeof(v_result->'selectedAnswers') is distinct from 'object'
    then raise invalid_parameter_value using message='Invalid guest attempt.'; end if;
    select * into v_topic from public.topics where id=v_result->>'topicId';
    if not found then raise invalid_parameter_value using message='Unknown guest topic.'; end if;
    v_count := jsonb_array_length(v_result->'questions');
    if (select count(distinct value->>'id') from jsonb_array_elements(v_result->'questions'))<>v_count then
      raise invalid_parameter_value using message='Duplicate guest questions.';
    end if;
    if exists(select 1 from jsonb_object_keys(v_result->'selectedAnswers') as k(id)
      where not exists(select 1 from jsonb_array_elements(v_result->'questions') q where q->>'id'=k.id)) then
      raise invalid_parameter_value using message='Answer outside guest attempt.';
    end if;
    -- Client timestamps, scores, XP, answer keys and explanations are never an
    -- authority. Only canonical question text/answers are written to history.
    insert into public.quiz_attempts(id,user_id,topic_id,topic_code,topic_title,
      mode,session_source,question_count,correct_answers,answered_questions,
      elapsed_seconds,earned_xp,auto_submitted,completed_at,is_guest_import)
    values(v_id,v_user,v_topic.id,v_topic.code,v_topic.title,v_mode,v_source,
      v_count,0,0,least(604800,greatest(0,coalesce((v_result->>'elapsedTimeMilliseconds')::bigint,0)/1000))::integer,
      0,coalesce((v_result->>'autoSubmitted')::boolean,false),v_time,true);
    v_correct:=0; v_answered:=0; v_order:=0;
    for v_question in select value from jsonb_array_elements(v_result->'questions') loop
      v_order:=v_order+1;
      select q.*, a.correct_option_index,a.explanation into v_bank
        from public.questions q join private.question_answers a on a.question_id=q.id
        where q.id=v_question->>'id' and q.topic_id=v_topic.id;
      if not found then raise invalid_parameter_value using message='Unknown guest question.'; end if;
      if jsonb_typeof(v_question->'options') is distinct from 'array' or
        (select jsonb_agg(value order by value) from jsonb_array_elements(v_question->'options'))
          is distinct from (select jsonb_agg(value order by value) from jsonb_array_elements(v_bank.options)) then
        raise invalid_parameter_value using message='Guest question options changed.';
      end if;
      v_selected:=null;
      if (v_result->'selectedAnswers') ? (v_question->>'id') then
        if (v_result->'selectedAnswers'->>(v_question->>'id')) !~ '^[0-9]+$' then raise invalid_parameter_value; end if;
        v_index:=(v_result->'selectedAnswers'->>(v_question->>'id'))::integer;
        if v_index<0 or v_index>=jsonb_array_length(v_question->'options') then raise invalid_parameter_value; end if;
        select (ordinality-1)::integer into v_selected from jsonb_array_elements_text(v_bank.options) with ordinality
          where value=v_question->'options'->>v_index limit 1;
        if v_selected is null then raise invalid_parameter_value; end if;
        v_answered:=v_answered+1;
        if v_selected=v_bank.correct_option_index then v_correct:=v_correct+1; end if;
      end if;
      -- Review must have an earlier wrong-answer origin in this user's book.
      if v_source='mistake_review' and not exists(select 1 from public.mistake_book_items
        where user_id=v_user and question_id=v_bank.id) then
        raise invalid_parameter_value using message='Guest review origin is missing.';
      end if;
      insert into public.quiz_attempt_items(attempt_id,question_id,question_order,question_snapshot,
        selected_option_index,correct_option_index,is_correct)
      values(v_id,v_bank.id,v_order,jsonb_build_object('id',v_bank.id,'topicId',v_topic.id,
        'questionText',v_bank.question_text,'options',v_bank.options,'explanation',v_bank.explanation,'shuffleOptions',false),
        v_selected,v_bank.correct_option_index,coalesce(v_selected=v_bank.correct_option_index,false));
    end loop;
    update public.quiz_attempts set correct_answers=v_correct,answered_questions=v_answered where id=v_id;
    if v_source='standard' then
      v_xp:=v_correct*10 + case when v_answered=v_count then 20 else 0 end + case when v_correct=v_count then 50 else 0 end;
      -- Guest learning credit contributes to private lifetime progress only.
      -- earned_xp stays ZERO, so period XP and competitive ranking are unchanged.
      update public.user_progress set total_xp=total_xp+v_xp,
        completed_quizzes=completed_quizzes+1,total_correct_answers=total_correct_answers+v_correct,
        total_quiz_questions=total_quiz_questions+v_count,
        highest_score=greatest(highest_score,round(v_correct::numeric/v_count*100,2))
        where user_id=v_user;
    end if;
    if coalesce((v_attempt->>'hidden')::boolean,false) then
      -- Mirror user-requested history deletion while retaining lifetime credit,
      -- the receipt and the separately maintained Mistake Book.
      delete from public.quiz_attempts where id=v_id and user_id=v_user;
    end if;
    v_added:=v_added+1;
  end loop;
  return jsonb_build_object('acceptedCount',jsonb_array_length(p_attempts),'importedCount',v_added);
end;
$$;
revoke all on function public.import_my_guest_learning(uuid,jsonb) from public,anon,authenticated;
grant execute on function public.import_my_guest_learning(uuid,jsonb) to authenticated;
notify pgrst, 'reload schema';
commit;
