"""Build an offline guest catalogue from the versioned, original question bank.

Reads legacy INSERT tuples and structured $bank$ JSON seed payloads; no database
credentials or user data are used. Canonical IDs/options/keys match the server
bank so guest learning can still be validated during account transfer.
"""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
STRING = r"E?'(?:''|[^'])*'"

# Topics temporarily withheld from learners. Keep in step with the server
# migrations that set `is_active = false` for the same topics; remove an id to
# bring the topic back.
HELD_TOPIC_IDS = {
    'topic-s1-01',  # Kemahiran Insaniah (20261110130000)
}

def unquote(value):
    if value.startswith('E'):
        value = value[1:]
    return value[1:-1].replace("''", "'").replace('\\n', '\n')

def build(*, include_semester_one_revision=True):
    migrations = ROOT / 'supabase/migrations'
    topics, questions, answers = {}, {}, {}
    for file in sorted(migrations.glob('*.sql')):
        text = file.read_text(encoding='utf-8-sig')
        topic_pattern = rf"\(\s*('topic-s\d-\d+')\s*,\s*({STRING})\s*,\s*([1-3])\s*,\s*({STRING})\s*,\s*({STRING})\s*,\s*(\d+)\s*,\s*true\s*\)"
        for m in re.finditer(topic_pattern, text):
            key, code, semester, title, description, order = m.groups()
            topics[unquote(key)] = dict(id=unquote(key), code=unquote(code), semester=int(semester), title=unquote(title), description=unquote(description), sortOrder=int(order))
        question_pattern = rf"\(\s*('s\d-\d+-q\d+')\s*,\s*('topic-s\d-\d+')\s*,\s*({STRING})\s*,\s*jsonb_build_array\((.*?)\)\s*,\s*(true|false)\s*,\s*(\d+)\s*,\s*true\s*\)"
        for m in re.finditer(question_pattern, text, re.S):
            key, topic, question, options, shuffle, order = m.groups()
            questions[unquote(key)] = dict(id=unquote(key), topicId=unquote(topic), questionText=unquote(question), options=[unquote(s) for s in re.findall(STRING, options)], shuffleOptions=shuffle == 'true')
        # Answer INSERT tuples have exactly these three fields.
        for m in re.finditer(rf"\(\s*('s\d-\d+-q\d+')\s*,\s*([0-3])\s*,\s*({STRING})\s*\)", text):
            key, correct, explanation = m.groups()
            answers[unquote(key)] = dict(correctOptionIndex=int(correct), explanation=unquote(explanation))
        for m in re.finditer(rf"update public.questions\s+set question_text\s*=\s*({STRING})\s+where id = ('[^']+');", text):
            question, key = m.groups()
            questions[unquote(key)]['questionText'] = unquote(question)
        # New banks are seeded from a JSON payload inside a transaction, rather
        # than literal SQL tuples. Include that payload in the offline asset.
        for payload in re.findall(r'\$bank\$(.*?)\$bank\$::jsonb', text, re.S):
            bank = json.loads(payload)
            for topic in bank['topics']:
                topics[topic['id']] = {key: topic[key] for key in
                    ['id', 'code', 'semester', 'title', 'description', 'sortOrder']}
            for question in bank['questions']:
                key = question['id']
                questions[key] = {field: question[field] for field in
                    ['id', 'topicId', 'questionText', 'options', 'shuffleOptions']}
                answers[key] = {field: question[field] for field in
                    ['correctOptionIndex', 'explanation']}
    for key, question in questions.items():
        question.update(answers[key])
        assert len(question['options']) == len(set(question['options'])) == 4
        assert question['topicId'] in topics
        assert 0 <= question['correctOptionIndex'] < 4
        assert question['explanation'].strip()
    rebalance = (migrations / '202607170008_rebalance_non_shuffled_answers.sql').read_text()
    for key, target in re.findall(r"\('([^']+)', ([0-3])\)", rebalance):
        question = questions[key]
        old, new = question['correctOptionIndex'], int(target)
        question['options'][old], question['options'][new] = question['options'][new], question['options'][old]
        question['correctOptionIndex'] = new
    # Preserve the original bank while allowing additional semester payloads.
    assert len([t for t in topics.values() if t['semester'] == 1]) == 7
    assert len([q for q in questions.values() if q['topicId'].startswith('topic-s1-')]) == 140
    if include_semester_one_revision:
        revision = json.loads((ROOT / 'content/semester1/semakan-2026.json').read_text(encoding='utf-8'))
        for topic in revision['topics']:
            topics[topic['id']] = topic
        for question_id in revision['retired']:
            del questions[question_id]
        additions = json.loads((ROOT / 'content/semester1/tambahan-disemak.json').read_text(encoding='utf-8'))
        for row in [*revision['questions'], *additions['questions']]:
            assert row['id'] not in questions and row['topicId'] in topics
            assert len(set(row['options'])) == 4 and 0 <= row['correctOptionIndex'] < 4
            questions[row['id']] = {field: row[field] for field in (
                'id', 'topicId', 'questionText', 'options', 'shuffleOptions',
                'correctOptionIndex', 'explanation')}
    for semester in (2, 3):
        path = ROOT / f'content/semester{semester}/semakan-2026.json'
        revision = json.loads(path.read_text(encoding='utf-8'))
        excluded_topics = set(revision.get('excludedExamTopicIds', []))
        for topic in revision['topics']:
            if topic['id'] in excluded_topics:
                continue
            assert topic['id'] not in topics
            topics[topic['id']] = topic
        for retired_id in revision['retired']:
            del questions[retired_id]
        for row in revision['questions']:
            if row['topicId'] in excluded_topics:
                continue
            assert row['id'] not in questions and row['topicId'] in topics
            assert len(row['options']) == len(set(row['options'])) == 4
            assert 0 <= row['correctOptionIndex'] < 4 and row['explanation'].strip()
            questions[row['id']] = {field: row[field] for field in (
                'id', 'topicId', 'questionText', 'options', 'shuffleOptions',
                'correctOptionIndex', 'explanation')}
    # November 2026 revision across all semesters (migration 20261111120000).
    revision = json.loads((ROOT / 'content/semakan-2026-11.json').read_text(encoding='utf-8'))
    for retired_id in revision['retired']:
        del questions[retired_id]
    for row in revision['questions']:
        assert row['id'] not in questions and row['topicId'] in topics
        assert len(row['options']) == len(set(row['options'])) == 4
        assert 0 <= row['correctOptionIndex'] < 4 and row['explanation'].strip()
        questions[row['id']] = {field: row[field] for field in (
            'id', 'topicId', 'questionText', 'options', 'shuffleOptions',
            'correctOptionIndex', 'explanation')}
    assert all(t['semester'] in [1, 2, 3] for t in topics.values())
    assert HELD_TOPIC_IDS <= topics.keys(), HELD_TOPIC_IDS - topics.keys()
    for topic_id in HELD_TOPIC_IDS:
        del topics[topic_id]
    questions = {k: q for k, q in questions.items() if q['topicId'] not in HELD_TOPIC_IDS}
    return dict(schemaVersion=1, topics=list(topics.values()), questions=list(questions.values()))

if __name__ == '__main__':
    target = ROOT / 'assets/guest/catalog.json'
    target.parent.mkdir(parents=True, exist_ok=True)
    catalog = build()
    target.write_text(json.dumps(catalog, ensure_ascii=False, indent=2)+'\n', encoding='utf-8')
    print(f"Built guest catalogue: {len(catalog['topics'])} topics, {len(catalog['questions'])} questions.")
