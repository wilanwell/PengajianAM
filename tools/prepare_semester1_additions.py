import json
from pathlib import Path

root = Path(__file__).resolve().parents[1]
source = root / 'content/reference_bank/private/drafts/semester-1-jurang-mpm-2026-11-05/draf.json'
items = json.loads(source.read_text(encoding='utf8'))['questions']
items[11]['questionText'] = 'Apakah kepentingan peruntukan imigresen negeri-negeri Borneo yang terkandung dalam MA63 dan Lampiran E?'
items[11]['explanation'] = 'Perkara V dan Lampiran E menyediakan aturan imigresen tertentu bagi negeri-negeri Borneo. Peruntukan ini menunjukkan bahawa aturan khusus wilayah diambil kira dalam pembentukan Malaysia.'
more = [
('1.2(c)', 'Pemeriksaan mendapati 30 daripada 300 lampu di kawasan P rosak dan 24 daripada 120 lampu di kawasan Q rosak. Kawasan manakah mempunyai peratus lampu rosak lebih tinggi?', ['P, kerana bilangan lampu rosaknya lebih besar.', 'Q, kerana peratus lampu rosaknya 20% berbanding 10% di P.', 'P, kerana peratus lampu rosaknya 20% berbanding 10% di Q.', 'Kedua-duanya sama kerana perbezaan bilangan lampu rosak hanya enam.'], 1, 'Peratus di P ialah 30/300 atau 10%, manakala di Q ialah 24/120 atau 20%. Data ini direka untuk latihan.'),
('1.2(f)', 'Sebuah persatuan mesti memilih satu cadangan yang mengambil masa tidak lebih empat minggu dan melibatkan sekurang-kurangnya 40 orang. Jika lebih daripada satu cadangan layak, kos paling rendah dipilih. Cadangan manakah dipilih?', ['A: tiga minggu, 45 orang, RM800.', 'B: empat minggu, 60 orang, RM700.', 'C: lima minggu, 70 orang, RM500.', 'D: dua minggu, 35 orang, RM400.'], 1, 'A dan B memenuhi kedua-dua syarat. Kos B lebih rendah daripada A. Angka ini ialah data latihan.'),
('2.4.1(c)', 'Sebuah jabatan menerima aduan bahawa permohonan sama diproses mengikut kriteria berbeza tanpa alasan direkodkan. Langkah manakah paling sesuai?', ['Gunakan kriteria bersama dan rekodkan alasan bagi setiap keputusan.', 'Hadkan bilangan permohonan tanpa memaklumkan kriteria.', 'Benarkan setiap pegawai menggunakan kaedah yang dirahsiakan.', 'Padam rekod keputusan selepas pemohon dimaklumkan.'], 0, 'Kriteria yang konsisten dan alasan yang direkodkan membolehkan keputusan disemak serta menyokong akauntabiliti.'),
('2.5.1(b)', 'Sebuah agensi Malaysia mendapati usaha perusahaan kecil terlalu bergantung pada satu pasaran eksport. Strategi manakah paling langsung mengurangkan risiko gangguan apabila permintaan pasaran itu merosot?', ['Menumpukan seluruh jualan pada pembeli yang sama.', 'Menghentikan pengumpulan maklumat mengenai pasaran lain.', 'Membantu perusahaan mencari beberapa pasaran dan pembeli baharu.', 'Mengehadkan latihan perusahaan kepada satu produk tanpa kajian permintaan.'], 2, 'Mempelbagaikan pasaran dan pembeli mengurangkan kebergantungan kepada satu sumber permintaan.')]
base = items[0]['mpm']
for n, (outcome, stem, options, key, reason) in enumerate(more, 25):
    items.append({'id': f'J26-S1-{n:02}', 'questionText': stem, 'options': options, 'correctOptionIndex': key, 'explanation': reason, 'mpm': {'paper': '900/1', 'outcome': outcome, 'printedPage': '8' if outcome.startswith('1.') else ('11' if outcome.startswith('2.4') else '14'), 'url': base['url']}, 'asasJawapan': ['Situasi dan data latihan berdasarkan kemahiran dalam sukatan MPM', None]})
topic = {'1.': '01', '2.1': '02', '2.2': '03', '2.3': '04', '2.4.1': '05', '2.4.2': '06', '2.5': '07'}
for x in items:
    h = x['mpm']['outcome']
    x['topicId'] = 'topic-s1-' + next(v for k,v in topic.items() if h.startswith(k))
    x['shuffleOptions'] = x['id'] != 'J26-S1-24'
    x['sortOrder'] = 100 + int(x['id'][-2:])
    assert len(x['options']) == len(set(x['options'])) == 4 and 0 <= x['correctOptionIndex'] < 4
out = root / 'content/semester1/tambahan-disemak.json'
out.write_text(json.dumps({'questions': items}, ensure_ascii=False, indent=2) + '\n', encoding='utf8')
print(f'Prepared {len(items)} questions at {out}')
