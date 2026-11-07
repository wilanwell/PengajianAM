"""Validate the original S3 bank and generate its append-only database seed.

Run after editorial review. Does not connect to Supabase or read credentials.
"""
import json
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONTENT = ROOT / 'content/semester3'
MIGRATION = ROOT / 'supabase/migrations/20261026131450_seed_semester_3_original_question_bank.sql'


def prepare():
    drafts = [json.loads((CONTENT / f'draft_{part}.json').read_text(encoding='utf-8'))
              for part in ['a', 'b']]
    drafts += [json.loads((CONTENT / f'extra_{part}.json').read_text(encoding='utf-8'))
               for part in ['a', 'b']]
    sources = {k: v for draft in drafts for k, v in draft['sources'].items()}
    sources['mpm-syllabus'] = 'https://www.mpm.edu.my/stpm/sukatan-pelajaran-peperiksaan-stpm-yang-dimurnikan/category/900-pengajian-am-2'
    sources['imt-gt'] = 'https://imtgt.org/'
    sources['asean-charter'] = 'https://asean.org/wp-content/uploads/2024/07/11th-reprint_The-ASEAN-Charter-11th.pdf'
    sources['supply-resilience'] = 'https://www.gov.uk/government/publications/supply-chain-resilience/dit-supply-chains-resilience-framework'
    sources['wto-facilitation'] = 'https://www.wto.org/english/tratop_e/dtt_e/dtt-tradfa_e.htm'
    sources['asean_disaster_cooperation'] = 'https://ahacentre.org/wp-content/uploads/2016/11/AADMER-DOCUMENT.pdf'
    sources['extra_asean_disaster'] = sources['asean_disaster_cooperation']
    sources['oic-objectives'] = 'https://www.oic-oci.org/en/departments/6'
    sources['unesco-education-tech'] = 'https://www.unesco.org/gem-report/en/publication/technology'
    all_questions = {q['id']: q for draft in drafts for q in draft['questions']}
    old_ids = lambda category: [f's3-{category}-q{i:02}' for i in range(1,11)]
    extra_ids = lambda category: [f's3-extra-{category}-q{i:02}' for i in range(1,11)]
    groups = [
        ('Dasar dan Hubungan Luar Malaysia',
         'Prinsip, faktor dan pelaksanaan dasar luar Malaysia serta hubungan diplomatik dengan negara lain.',
         old_ids('01') + extra_ids('policy')),
        ('Kerjasama Serantau dan Global',
         'Hubungan dua hala dan pelbagai hala, ASEAN, wadah global serta sumbangan Malaysia dalam kerjasama antarabangsa.',
         old_ids('02') + old_ids('03')),
        ('Ekonomi dan Daya Saing Antarabangsa',
         'Perdagangan, pelaburan, rantaian bekalan dan daya saing Malaysia dalam hubungan ekonomi antarabangsa.',
         old_ids('04') + extra_ids('economy')),
        ('Sosial, Budaya, Sains dan Teknologi',
         'Kerjasama pendidikan, pertukaran budaya, penyelidikan dan teknologi antara Malaysia dengan negara lain.',
         old_ids('05') + extra_ids('social')),
        ('Alam Sekitar dan Keselamatan Rentas Sempadan',
         'Kerjasama Malaysia menangani pencemaran, perubahan iklim, bencana serta keselamatan pelayaran dan digital.',
         old_ids('06') + extra_ids('environment')),
    ]
    topics, questions = [], []
    for number, (title, description, question_ids) in enumerate(groups, 1):
        topic_id = f'topic-s3-{number:02}'
        topics.append(dict(id=topic_id, code=f'S3-{number:02}', semester=3,
                           title=title, description=description, sortOrder=number))
        for old_id in question_ids:
                q = dict(all_questions[old_id])
                q.update(id=f's3-{number:02}-q{len([x for x in questions if x["topicId"] == topic_id])+1:02}',
                         topicId=topic_id, sourceDraftId=old_id,
                         sortOrder=len([x for x in questions if x['topicId'] == topic_id])+1)
                if old_id == 's3-02-q04':
                    q['sourceKeys'] = ['imt-gt']
                if old_id in ['s3-02-q03', 's3-02-q08']:
                    q['sourceKeys'] = ['asean-charter']
                if old_id == 's3-04-q03':
                    q['sourceKeys'] = ['supply-resilience']
                    q['options'] = [o.replace('Melayakkan pembekal alternatif di beberapa lokasi',
                                              'Mendapatkan pembekal alternatif yang layak di beberapa lokasi')
                                    for o in q['options']]
                if old_id == 's3-04-q09':
                    q['sourceKeys'] = ['wto-facilitation']
                if old_id == 's3-04-q01':
                    q['explanation'] = q['explanation'].replace('Tarif ialah duti terhadap barangan yang diimport.',
                        'Dalam konteks ini, tarif ialah duti import terhadap barangan.')
                if old_id == 's3-05-q06':
                    q['sourceKeys'] = ['unesco-education-tech']
                if old_id == 's3-extra-economy-q08':
                    q['options'] = [o.replace('Ia belum menunjukkan perbezaan sumbangan nilai ditambah domestik antara X dengan Y',
                        'Nilai kasar yang sama tidak bermaksud sumbangan nilai ditambah domestik yang sama')
                        for o in q['options']]
                if old_id == 's3-extra-economy-q10':
                    q['difficulty'] = 'medium'
                questions.append(q)
    bank = dict(schemaVersion=1, semester=3, language='ms-MY',
                curriculum='MPM Pengajian Am yang dimurnikan, kohort STPM 2026',
                scope='Original objective practice for Malaysia and foreign relations; app topic groupings, not official MPM topic titles or a complete 900/3 examination.',
                difficultyNote='Editorial estimates; not psychometrically calibrated.',
                preparedOn='2026-10-26', topics=topics, questions=questions, sources=sources)
    validate(bank)
    (CONTENT / 'question-bank.json').write_text(json.dumps(bank, ensure_ascii=False, indent=2)+'\n', encoding='utf-8')
    (CONTENT / 'question-bank.txt').write_text(render_review(bank), encoding='utf-8')
    MIGRATION.write_text(render_sql(bank), encoding='utf-8')
    report = dict(status='PASS', questionCount=100, topicCount=5,
                  questionsPerTopic=dict(Counter(q['topicId'] for q in questions)),
                  correctAnswerPositions=dict(Counter(q['correctOptionIndex'] for q in questions)),
                  combinationQuestions=sum(not q['shuffleOptions'] for q in questions),
                  difficulty=dict(Counter(q['difficulty'] for q in questions)))
    (CONTENT / 'validation.json').write_text(json.dumps(report, indent=2)+'\n', encoding='utf-8')
    print(json.dumps(report))


def validate(bank):
    topics, questions = bank['topics'], bank['questions']
    assert len(topics) == 5 and len(questions) == 100
    assert len({q['id'] for q in questions}) == 100
    assert len({q['questionText'].strip().casefold() for q in questions}) == 100
    assert Counter(q['topicId'] for q in questions) == Counter({t['id']:20 for t in topics})
    for q in questions:
        assert len(q['options']) == 4 and len(set(q['options'])) == 4, q['id']
        assert all(isinstance(x, str) and x.strip() for x in q['options'])
        assert isinstance(q['correctOptionIndex'], int) and 0 <= q['correctOptionIndex'] < 4
        assert len(q['explanation'].strip()) >= 40 and q['questionText'].strip()
        assert q['difficulty'] in ['easy', 'medium', 'hard']
        assert q['sourceKeys'] and all(key in bank['sources'] for key in q['sourceKeys'])
        assert isinstance(q['shuffleOptions'], bool)
        if '\nIV ' in q['questionText']:
            assert q['shuffleOptions'] is False, q['id']
        assert '\ufffd' not in json.dumps(q, ensure_ascii=False)


def render_review(bank):
    lines = [bank['curriculum'], bank['scope'], '', 'Semua soalan asal; bukan soalan rasmi MPM.', '']
    for t in bank['topics']:
        lines += [t['code']+' '+t['title'], t['description'], '']
        for q in [x for x in bank['questions'] if x['topicId'] == t['id']]:
            lines += [q['id']+' '+q['questionText']]
            lines += [f'{"ABCD"[i]}. {o}' for i,o in enumerate(q['options'])]
            lines += ['Jawapan: '+'ABCD'[q['correctOptionIndex']], 'Penerangan: '+q['explanation'],
                      'Rujukan: '+'; '.join(bank['sources'][k] for k in q['sourceKeys']), '']
    return '\n'.join(lines)+'\n'


def render_sql(bank):
    # Only stable runtime fields are loaded. Sources/editorial metadata stay in
    # the versioned content artifact, and canonical answers stay private.
    data = dict(topics=bank['topics'], questions=[{k:q[k] for k in
                ['id','topicId','questionText','options','shuffleOptions','sortOrder','correctOptionIndex','explanation']}
                for q in bank['questions']])
    payload = json.dumps(data, ensure_ascii=False, separators=(',',':'))
    assert '$bank$' not in payload
    return '''-- Original Semester 3 practice bank. See content/semester3/question-bank.json.
-- Append only: conflicting existing content aborts instead of being overwritten.
-- No changes to profiles, progress, history, RPCs, permissions or policies.
begin;
set local lock_timeout = '5s';
set local statement_timeout = '45s';
do $seed$
declare
  bank jsonb := $bank$'''+payload+'''$bank$::jsonb;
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
  from jsonb_array_elements(bank->'topics') x
  on conflict(id) do nothing;
  insert into public.questions(id,topic_id,question_text,options,shuffle_options,sort_order,is_active)
  select x->>'id',x->>'topicId',x->>'questionText',x->'options',
         (x->>'shuffleOptions')::boolean,(x->>'sortOrder')::integer,true
  from jsonb_array_elements(bank->'questions') x
  on conflict(id) do nothing;
  insert into private.question_answers(question_id,correct_option_index,explanation)
  select x->>'id',(x->>'correctOptionIndex')::integer,x->>'explanation'
  from jsonb_array_elements(bank->'questions') x
  on conflict(question_id) do nothing;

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
  ) then raise exception 'Semester 3 question/answer collision or incomplete seed'; end if;
  if exists (
    select 1 from jsonb_array_elements(bank->'topics') x
    left join public.topics t on t.id=x->>'id'
    where t.id is null or t.code is distinct from x->>'code'
       or t.semester is distinct from (x->>'semester')::smallint
       or t.title is distinct from x->>'title'
       or t.description is distinct from x->>'description'
       or t.sort_order is distinct from (x->>'sortOrder')::integer
       or not t.is_active or t.question_count<>20
  ) then raise exception 'Semester 3 topic collision or incorrect question count'; end if;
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
where t.id in ('topic-s3-01','topic-s3-02','topic-s3-03','topic-s3-04','topic-s3-05')
group by t.id order by t.sort_order;
'''


if __name__ == '__main__':
    prepare()
