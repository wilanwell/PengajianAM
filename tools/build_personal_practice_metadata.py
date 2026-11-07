"""Bundle editorial ABK skill tags; never modifies the deployed question bank."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONCEPTS = [
    dict(id='series', title='Siri dan kategori', media=['single_bar','single_line','bar','line'],
         summary='Bezakan satu siri nilai dengan beberapa siri yang dibandingkan secara berasingan.',
         cues=['Kenal pasti bilangan siri yang perlu ditunjukkan.',
               'Nilai siri berasingan tidak semestinya membentuk satu jumlah.',
               'Bagi arahan umum tertentu, bar dan garis kompaun boleh menjadi alternatif yang sah.']),
    dict(id='parts', title='Jumlah dan pecahan', media=['stack','area'],
         summary='Kenal pasti bahagian yang saling melengkapi untuk membina jumlah keseluruhan.',
         cues=['Pastikan bahagian menggunakan unit yang sama dan tidak bertindih.',
               'Baca sama ada jumlah dan pecahannya diminta bersama.',
               'Perkataan jumlah sahaja belum menentukan komponen; struktur data mesti diperiksa.']),
    dict(id='units', title='Gabungan ukuran', media=['combo','combo_stack'],
         summary='Padankan dua ukuran berlainan sambil mengekalkan tugas perbandingan atau pecahan.',
         cues=['Kenal pasti setiap ukuran dan unitnya.',
               'Semak sama ada bahagian bar membandingkan siri atau membina satu jumlah.',
               'Ukuran kedua perlu diwakili dengan skala yang sesuai.']),
    dict(id='pairs', title='Pasangan kumpulan', media=['pyramid','pyramid_stack'],
         summary='Baca struktur dua kumpulan berpasangan bersama kategori, masa dan pecahannya.',
         cues=['Cari dua kumpulan utama yang menggunakan unit sama.',
               'Bezakan perbandingan berasingan daripada jumlah bersama pecahan.',
               'Jantina sahaja belum menentukan jenis piramid; kategori dan masa juga penting.']),
    dict(id='age', title='Selang kelas umur', media=['age'],
         summary='Kenal pasti selang umur berurutan yang sama lebar pada dua kumpulan.',
         cues=['Semak bahawa kelas umur berurutan dan sama lebar.',
               'Bandingkan dua kumpulan dalam kelas yang sama.',
               'Nama negeri, sektor atau bidang ialah kategori diskret, bukan selang umur.']),
    dict(id='change', title='Perubahan bertanda', media=['diverge','diverge_line'],
         summary='Bezakan kadar biasa daripada perubahan yang boleh berada di atas atau di bawah sifar.',
         cues=['Periksa tanda positif dan negatif serta makna aras sifar.',
               'Bezakan kategori perbandingan daripada siri masa berkala.',
               'Peratus perubahan bukan semestinya bahagian satu jumlah 100%.']),
    dict(id='composition', title='Komposisi carta pai', media=['pie','pies','tier'],
         summary='Bezakan satu keseluruhan, dua keseluruhan dan dua pengelasan terhadap keseluruhan sama.',
         cues=['Pastikan bahagian meliputi keseluruhan dan tidak bertindih.',
               'Dua tahun atau kumpulan keseluruhan boleh dibandingkan menggunakan pai berasingan.',
               'Dua pengelasan pada satu populasi dan masa memerlukan pembacaan yang berbeza.']),
]

def build():
    bank=json.loads((ROOT/'content/semester2/question-bank.json').read_text(encoding='utf-8'))
    family={media:c['id'] for c in CONCEPTS for media in c['media']}
    tags={q['id']:dict(conceptId=family[q['mediaKind']],mediaKind=q['mediaKind']) for q in bank['questions']}
    assert len(tags)==100 and len({t['conceptId'] for t in tags.values()})==7
    value=dict(schemaVersion=1,contentVersion='abk-2026-10-26-v1',topicId='topic-s2-01',
               concepts=CONCEPTS,questions=tags)
    path=ROOT/'assets/personal_practice/abk_metadata.json'
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(json.dumps(value,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print('Bundled 100 ABK question tags across 7 skills; existing bank unchanged.')

if __name__=='__main__': build()
