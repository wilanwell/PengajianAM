"""Reproduce the completed run and record the assistant's case-by-case review.

No API calls. Review applies to these exact recorded outputs, not future runs.
"""
import csv
import hashlib
import html
import json
import os
import statistics
from pathlib import Path

OUT = Path('build/release-checks/openai-abk-evidence-v1')
BASE = Path('build/release-checks/gemini-abk-evidence-v1')
def read(path):
    return json.loads(path.read_text(encoding='utf-8'))
def write(name, value):
    (OUT / name).write_text(json.dumps(value, ensure_ascii=False, indent=2)+'\n', encoding='utf-8')
def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

cases = read(OUT/'cases.json')
results = read(OUT/'results.json')['results']
baseline = {r['caseId']: r for r in read(BASE/'selection-report.json')['results']}
oldflows = {r['caseId']: r for r in read(BASE/'flow-report.json')['results']}
oldnotes = {r['caseId']: r for r in read(BASE/'review-notes.json')}
entries = read(OUT/'entries.json')
completion = read(OUT/'completion.json')
assert completion['dispatches'] == len(results) == len(cases) == len(entries) == 60
assert not completion['stopped'] and completion['credentialFileRemoved']
key_file = os.environ.get('ABK_EVAL_KEY_FILE')
assert not key_file or not Path(key_file).exists()
assert sha(BASE/'cases.json') == read(OUT/'preregistration.json')['casesSha256']

# Manually reviewed against full question, answer pair and the fixed contrast.
changed_notes = {
 'abk-fresh-04': '100% keseluruhan dan tiga bahagian dalam satu bar penuh menyokong komponen secara langsung.',
 'abk-unseen-04': 'Pengelasan sekali sahaja dan jumlah bersama sumbangan dalam bar sama menyokong komponen; unit RM juta kekal.',
 'abk-unseen-05': 'Cebisan sumber tenaga yang membina jumlah bersama arahan sempadan kumulatif menyokong garis komponen. Petikan mesti dipaparkan bersama soalan penuh yang turut menyebut hidro.',
 'abk-fresh-07': 'Pecahan membina jumlah harian menyokong bar komponen; larangan mencampurkan peratus dengan kilogram relevan kepada ukuran kedua. Arahan garis jelas dalam soalan penuh.',
 'abk-unseen-07': 'Perbandingan kargo secara berasingan dan larangan jumlah unik menjelaskan kompaun. Petikan pertama terpotong; ukuran kos dan arahan gabungan dibaca pada soalan penuh.',
 'abk-unseen-08': 'Jumlah tenaga dengan pecahan hidro/solar dan tarif berunit lain ialah bukti pelengkap bagi gabungan komponen dan garis.',
 'abk-fresh-09': 'Pecahan meliputi jumlah dan satu bar setiap sisi menyokong piramid komponen. Cebisan bahasa/pengurusan tidak menggantikan senarai bidang penuh.',
 'abk-fresh-11': 'Dua kumpulan klinik mengikut umur dan kelas sama lebar tanpa pecahan tambahan membezakan histogram piramid daripada komponen.',
 'abk-unseen-11': 'Dua sisi pulau dan bar tahun berasingan pada setiap sisi menyokong piramid kompaun, tanpa tindanan jumlah tahun.',
 'abk-fresh-12': 'Kelas umur lima tahun berurutan tanpa jurang dan satu bilangan setiap kumpulan/kelas menyokong histogram piramid.',
 'abk-fresh-14': 'Kenaikan/penurunan dan pengekalan sifar sebagai tiada perubahan relevan kepada bar memesong; soalan penuh menetapkan satu kadar setiap cawangan.',
 'abk-fresh-15': 'Sifar/defisit dan kedudukan siri terhadap sifar sepanjang masa menyokong garis memesong. Tiada penukaran baki wang kepada kadar.',
 'abk-unseen-16': 'Sifar/negatif dan penekanan kedudukan siri relatif sifar menyokong garis memesong tanpa mendakwa graf lain mustahil merentas sifar.',
 'abk-fresh-17': 'Zon membina semua keluasan satu taman bersama satu taman/tahun menyokong satu keseluruhan pai; bukan alasan satu tahun semata-mata.',
 'abk-unseen-17': 'Komposisi semua sukarelawan sebuah program dan kategori eksklusif yang meliputi keseluruhan menyokong pai mudah.',
 'abk-fresh-18': 'Jumlah tersendiri bagi setiap pulau dan sektor meliputi setiap keseluruhan menyokong pai berbanding tanpa bergantung pada tahun.',
 'abk-fresh-20': 'Keseluruhan tersendiri bagi setiap suku dan bukan dua pengelasan satu kumpulan membezakan pai berbanding daripada bertingkat; jumlah 500 yang sama tidak mengubah struktur.',
 'abk-unseen-20': 'Keseluruhan belanjawan berasingan setiap tahun dan kategori meliputi setiap keseluruhan menyokong pai berbanding.',
}
reviews=[]; comparisons=[]; fragments=[]
for c,r,entry in zip(cases,results,entries):
    cid=c['id']; assert cid==r['caseId']
    assert r['outcome']=='selected' and r['httpStatus']==200 and r['model']=='gpt-6-luna'
    selection=r['nativeSelection']; assert set(selection)=={'status','cue_ids'}
    ids=selection['cue_ids']; assert len(ids)==len(set(ids))==2
    choices={x['id']:x['quote'] for x in entry['choices']}
    assert all(x in choices for x in ids)
    assert r['explanation']['key_cues']==[choices[x] for x in ids]
    assert all(choices[x] in c['questionText'] for x in ids)
    for field in ['correct_answer','selected_answer','why_selected','why_correct','self_check']:
        assert r['explanation'][field]==oldflows[cid]['explanation'][field],(cid,field)
    same=set(ids)==set(baseline[cid]['nativeSelection']['cue_ids'])
    assert same == (cid not in changed_notes),cid
    note=oldnotes[cid]['notes'] if same else changed_notes[cid]
    reviews.append({'caseId':cid,'selectionDecision':'acceptable','flowDecision':'acceptable','sameEvidenceSetAsGemini':same,'notes':note,'findings':[]})
    comparisons.append({'caseId':cid,'suite':c['suite'],'geminiSelection':'acceptable','openaiSelection':'acceptable','regression':False,'sameEvidenceSet':same})
    esc=lambda x: html.escape(str(x))
    exp=r['explanation']
    fragments.append(f'''<details id="{esc(cid)}"><summary>{esc(cid)} <span>Lulus · {"Petikan sama" if same else "Petikan berbeza"}</span></summary>
<p class="question">{esc(c['questionText'])}</p><p><b>Jawapan rujukan:</b> {esc(c['correctAnswer'])}<br><b>Pilihan salah:</b> {esc(c['selectedAnswer'])}</p>
<h3>Petunjuk dipilih AI</h3><ul>{''.join('<li>'+esc(q)+'</li>' for q in exp['key_cues'])}</ul>
<h3>Penerangan rujukan (bukan dijana AI)</h3><p>{esc(exp['why_selected'])}</p><p>{esc(exp['why_correct'])}</p><p><b>Semakan kendiri:</b> {esc(exp['self_check'])}</p>
<p class="note"><b>Semakan:</b> {esc(note)}</p></details>''')

prompt=sum(r['usage']['prompt_tokens'] for r in results)
output=sum(r['usage']['completion_tokens'] for r in results)
cached=sum(r['usage']['prompt_tokens_details'].get('cached_tokens',0) for r in results)
cachewrite=sum(r['usage']['prompt_tokens_details'].get('cache_write_tokens',0) for r in results)
reasoning=sum(r['usage']['completion_tokens_details'].get('reasoning_tokens',0) for r in results)
assert cached==cachewrite==0  # Revisit accounting if future provider usage differs.
cost=(prompt*0.1+output*0.5)/1_000_000
latencies=sorted(r['latencyMs'] for r in results)
summary={
 'model':'gpt-6-luna','completedRequests':60,'schemaPasses':60,'semanticSelectionPasses':60,'referenceFlowPasses':60,
 'regressionsAgainstGeminiEvidenceV1':0,'sameEvidenceSets':sum(x['sameEvidenceSet'] for x in comparisons),'differentEvidenceSets':len(changed_notes),
 'promptTokens':prompt,'completionTokensIncludingReasoning':output,'reasoningTokensIncluded':reasoning,'cachedInputTokens':cached,'cacheWriteTokens':cachewrite,
 'estimatedApiCostUsd':cost,'costMethod':'Reported tokens at verified Standard list prices; before any tax/FX; not a billing invoice.',
 'medianLatencyMs':statistics.median(latencies),'p95LatencyMs':latencies[56],'maximumLatencyMs':max(latencies),
 'testsPassedThisRun':28,'credentialFileRemoved':True,'automaticRetries':0,'appActivated':False,
 'reviewer':'Same assistant, unblinded semantic review of all full questions and selected quotes; unchanged reference fields verified separately.',
 'limitations':['Same 60 development/regression scenarios; not a new independent holdout.','Only evidence selection is generated by AI; this does not validate free explanations or new-question generation.','Some exact quotes are fragments; show alongside the complete question and reference explanation.','One live run; future model output remains nondeterministic.'],
 'baselineSha256':sha(BASE/'cases.json'),'executedRunnerSha256':sha(OUT/'runner-as-executed.ts'),
}
write('review-notes.json',reviews);write('comparison.json',comparisons);write('verification.json',summary)
with (OUT/'comparison.csv').open('w',encoding='utf-8-sig',newline='') as f:
    writer=csv.DictWriter(f,fieldnames=list(comparisons[0]));writer.writeheader();writer.writerows(comparisons)
page=f'''<!doctype html><html lang="ms"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>ABK OpenAI — 60 senario</title>
<style>body{{font:16px/1.65 system-ui,sans-serif;background:#f3f7fc;color:#17304e;margin:0}}main{{max-width:1050px;margin:auto;padding:36px 22px}}h1{{line-height:1.2}}.stats{{display:flex;flex-wrap:wrap;gap:14px}}.stats div,details,.intro{{background:white;border:1px solid #dbe5f0;border-radius:14px;padding:18px;margin:12px 0}}.stats b{{display:block;font-size:29px}}summary{{cursor:pointer;font-weight:700}}summary span{{float:right;color:#26734c;font-size:14px}}.question{{white-space:pre-wrap}}.note{{background:#eaf2fc;padding:15px;border-radius:10px}}h3{{font-size:17px}}input{{width:min(450px,90%);padding:12px;border:1px solid #abc;border-radius:9px}}a{{color:#155bd6}}small{{color:#52667d}}</style>
<main><small>29 Oktober 2026 · Penilaian pembangunan · Belum aktif dalam aplikasi</small><h1>Rujukan + OpenAI: 60 senario ABK</h1>
<div class="stats"><div><b>60 / 60</b>Petunjuk AI diterima</div><div><b>0</b>Regresi dikesan</div><div><b>US${cost:.6f}</b>Anggaran penggunaan API</div></div>
<div class="intro"><p>GPT-6 Luna memilih dua petunjuk asal. Fakta, jawapan dan semakan kendiri datang daripada rujukan yang telah disemak. Ini <b>bukan</b> ujian penjanaan penerangan bebas atau soalan baharu.</p>
<p>Gemini terdahulu: 60/60. OpenAI: 60/60. Sebanyak {summary['sameEvidenceSets']} set petikan sama dan {summary['differentEvidenceSets']} berbeza, semuanya disemak bersama soalan penuh. Tiada dakwaan OpenAI lebih tepat daripada Gemini daripada set ini.</p>
<p>{prompt:,} token input + {output:,} token output (termasuk {reasoning:,} token penaakulan). Anggaran mengikut <a href="https://developers.openai.com/api/docs/models/gpt-6-luna">harga rasmi</a>, bukan invois. Median respons {statistics.median(latencies)/1000:.2f}s; P95 {latencies[56]/1000:.2f}s.</p>
<p>28 ujian teknikal lulus. 60 respons HTTP 200. Tiada percubaan semula. Fail kunci sementara dipadam. Kunci dashboard ditetapkan tamat selepas satu hari.</p>
<p><b>Had bukti:</b> satu pusingan pada 60 kes pembangunan yang pernah digunakan; semakan oleh pembantu yang sama, bukan penilaian bebas. Petikan terpotong perlu kekal bersama soalan penuh.</p></div>
<label for="filter">Cari ID atau kandungan</label><br><input id="filter" placeholder="Contoh: abk-fresh-07 atau histogram">
{''.join(fragments)}<footer><p>AI kekal belum diaktifkan dalam aplikasi. Penjanaan soalan baharu memerlukan penilaian berasingan.</p></footer></main>
<script>document.getElementById('filter').addEventListener('input',e=>{{const q=e.target.value.toLowerCase();document.querySelectorAll('details').forEach(d=>d.hidden=!d.textContent.toLowerCase().includes(q));}});</script></html>'''
(OUT/'report.html').write_text(page,encoding='utf-8')
print(json.dumps(summary,ensure_ascii=True,indent=2))
