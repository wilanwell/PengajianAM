import json
from pathlib import Path

root = Path(__file__).resolve().parents[1]
questions = json.loads((root / 'content/semester1/tambahan-disemak.json').read_text(encoding='utf8'))['questions']
payload = json.dumps(questions, ensure_ascii=False, separators=(',', ':'))
assert '$questions$' not in payload and len(questions) == 28
sql = """begin;
set local lock_timeout = '5s';
lock table public.topics, public.questions, private.question_answers in share row exclusive mode;
do $change$
declare data jsonb := $questions$""" + payload + """$questions$::jsonb;
fingerprint text;
begin
select md5(string_agg(md5(concat_ws(chr(31), q.id, q.topic_id, t.title,
q.question_text, q.options->>0, q.options->>1, q.options->>2,
q.options->>3, q.shuffle_options::text, a.correct_option_index::text,
a.explanation)), '' order by q.id collate "C")) into fingerprint
from public.questions q join public.topics t on t.id=q.topic_id
left join private.question_answers a on a.question_id=q.id
where t.semester=1 and t.is_active and q.is_active;
if fingerprint is distinct from 'a390d97fed8645b163d591adc89981fb' then
  raise exception 'Semester 1 changed since last verification';
end if;
if exists(select 1 from public.questions q join jsonb_array_elements(data) x on q.id=x->>'id') then
  raise exception 'Question ID already exists';
end if;
insert into public.questions (id,topic_id,question_text,options,shuffle_options,sort_order,is_active)
select x->>'id',x->>'topicId',x->>'questionText',x->'options',
(x->>'shuffleOptions')::boolean,(x->>'sortOrder')::integer,true
from jsonb_array_elements(data) x;
insert into private.question_answers(question_id,correct_option_index,explanation)
select x->>'id',(x->>'correctOptionIndex')::integer,x->>'explanation'
from jsonb_array_elements(data) x;
if (select count(*) from public.questions where is_active and id in
  (select x->>'id' from jsonb_array_elements(data) x)) <> 28 then
  raise exception 'Incomplete insertion';
end if;
if exists(select 1 from public.topics t where t.semester=1 and
 t.question_count<>(select count(*) from public.questions q where q.topic_id=t.id and q.is_active)) then
  raise exception 'Topic counts inconsistent';
end if;
end;
$change$;
commit;
"""
(root / 'supabase/migrations/20261105142526_add_semester_one_reviewed_questions.sql').write_text(sql, encoding='utf8')
