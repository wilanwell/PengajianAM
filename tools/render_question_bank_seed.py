"""Render an append-only runtime seed from a reviewed question-bank artifact."""
import json


def render_sql(bank):
    semester = int(bank['semester'])
    data = dict(topics=bank['topics'], questions=[{k: q[k] for k in
        ['id', 'topicId', 'questionText', 'options', 'shuffleOptions',
         'sortOrder', 'correctOptionIndex', 'explanation']}
        for q in bank['questions']])
    payload = json.dumps(data, ensure_ascii=False, separators=(',', ':'))
    topic_ids = ','.join("'" + t['id'].replace("'", "''") + "'" for t in bank['topics'])
    assert '$bank$' not in payload
    return f'''-- Original Semester {semester} practice bank; editorial sources in content/semester{semester}.
-- Append only. A conflicting ID or changed existing content aborts the transaction.
-- No profile, progress, history, RPC, permission or policy changes.
begin;
set local lock_timeout = '5s';
set local statement_timeout = '45s';
do $seed$
declare
  bank jsonb := $bank${payload}$bank$::jsonb;
  old_questions text;
  old_answers text;
  old_topics text;
begin
  select md5(coalesce(string_agg(to_jsonb(q)::text,'|' order by q.id),''))
    into old_questions from public.questions q where q.id not in
      (select x->>'id' from jsonb_array_elements(bank->'questions') x);
  select md5(coalesce(string_agg(to_jsonb(a)::text,'|' order by a.question_id),''))
    into old_answers from private.question_answers a where a.question_id not in
      (select x->>'id' from jsonb_array_elements(bank->'questions') x);
  select md5(coalesce(string_agg(to_jsonb(t)::text,'|' order by t.id),''))
    into old_topics from public.topics t where t.id not in
      (select x->>'id' from jsonb_array_elements(bank->'topics') x);

  insert into public.topics(id,code,semester,title,description,sort_order,is_active)
  select x->>'id',x->>'code',(x->>'semester')::smallint,x->>'title',
         x->>'description',(x->>'sortOrder')::integer,true
  from jsonb_array_elements(bank->'topics') x on conflict(id) do nothing;
  insert into public.questions(id,topic_id,question_text,options,shuffle_options,sort_order,is_active)
  select x->>'id',x->>'topicId',x->>'questionText',x->'options',
         (x->>'shuffleOptions')::boolean,(x->>'sortOrder')::integer,true
  from jsonb_array_elements(bank->'questions') x on conflict(id) do nothing;
  insert into private.question_answers(question_id,correct_option_index,explanation)
  select x->>'id',(x->>'correctOptionIndex')::integer,x->>'explanation'
  from jsonb_array_elements(bank->'questions') x on conflict(question_id) do nothing;

  if exists (
    select 1 from jsonb_array_elements(bank->'questions') x
    left join public.questions q on q.id=x->>'id'
    left join private.question_answers a on a.question_id=q.id
    where q.id is null or a.question_id is null
       or q.topic_id is distinct from x->>'topicId'
       or q.question_text is distinct from x->>'questionText'
       or q.options is distinct from x->'options'
       or q.shuffle_options is distinct from (x->>'shuffleOptions')::boolean
       or q.sort_order is distinct from (x->>'sortOrder')::integer
       or not q.is_active
       or a.correct_option_index is distinct from (x->>'correctOptionIndex')::integer
       or a.explanation is distinct from x->>'explanation'
  ) then raise exception 'Question/answer collision or incomplete seed'; end if;
  if exists (
    select 1 from jsonb_array_elements(bank->'topics') x
    left join public.topics t on t.id=x->>'id'
    where t.id is null or t.code is distinct from x->>'code'
       or t.semester is distinct from (x->>'semester')::smallint
       or t.title is distinct from x->>'title'
       or t.description is distinct from x->>'description'
       or t.sort_order is distinct from (x->>'sortOrder')::integer
       or not t.is_active or t.question_count <> (
         select count(*) from jsonb_array_elements(bank->'questions') q
         where q->>'topicId'=x->>'id')
  ) then raise exception 'Topic collision or incorrect question count'; end if;
  if old_questions is distinct from (
    select md5(coalesce(string_agg(to_jsonb(q)::text,'|' order by q.id),''))
    from public.questions q where q.id not in
      (select x->>'id' from jsonb_array_elements(bank->'questions') x)
  ) or old_answers is distinct from (
    select md5(coalesce(string_agg(to_jsonb(a)::text,'|' order by a.question_id),''))
    from private.question_answers a where a.question_id not in
      (select x->>'id' from jsonb_array_elements(bank->'questions') x)
  ) or old_topics is distinct from (
    select md5(coalesce(string_agg(to_jsonb(t)::text,'|' order by t.id),''))
    from public.topics t where t.id not in
      (select x->>'id' from jsonb_array_elements(bank->'topics') x)
  ) then raise exception 'Existing learning content changed unexpectedly'; end if;
end $seed$;
commit;
select t.code,t.title,t.semester,t.question_count,
       count(q.id) as active_questions,count(a.question_id) as answer_keys
from public.topics t
left join public.questions q on q.topic_id=t.id and q.is_active
left join private.question_answers a on a.question_id=q.id
where t.id in ({topic_ids})
group by t.id order by t.sort_order;
'''
