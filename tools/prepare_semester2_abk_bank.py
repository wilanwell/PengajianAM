"""Original instruction-to-media practice; source analysis in content/semester2.

These are invented practice directives, not reproduced STPM questions or data.
Accepted alternatives are recorded so no distractor is another valid answer.
"""
import json
import random
from render_question_bank_seed import render_sql
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'content/semester2'
LABELS = {
    'single_bar': 'Graf bar mudah (tunggal)', 'single_line': 'Graf garis tunggal',
    'bar': 'Graf bar kompaun', 'line': 'Graf garis kompaun',
    'stack': 'Graf bar komponen', 'area': 'Graf garis komponen',
    'combo': 'Graf gabungan bar kompaun dan garis',
    'combo_stack': 'Graf gabungan bar komponen dan garis',
    'pyramid': 'Graf bar piramid kompaun',
    'pyramid_stack': 'Graf bar piramid komponen',
    'age': 'Graf histogram piramid',
    'diverge': 'Graf bar memesong', 'diverge_line': 'Graf garis memesong',
    'pie': 'Carta pai mudah', 'pies': 'Carta pai berbanding',
    'tier': 'Carta pai bertingkat (tong/silinder)',
}
RULES = {
    'single_bar': ('Satu nilai dibandingkan bagi setiap kategori. Graf bar mudah mencukupi; graf kompaun memerlukan beberapa siri perbandingan.', ['mpm-syllabus']),
    'single_line': ('Hanya satu jumlah keseluruhan diplot pada setiap titik masa, tanpa pecahan. Oleh itu satu garis mencukupi; perkataan jumlah sahaja tidak mewajibkan graf komponen.', ['mpm2021', 'mpm-syllabus']),
    'bar': ('Nilai beberapa siri dibandingkan secara berasingan; arahan tidak meminta pecahan bertindan yang membentuk satu jumlah.', ['mpm2022']),
    'line': ('Beberapa siri dipaparkan sepanjang masa secara berasingan. Graf garis kompaun sesuai; graf bar kompaun juga boleh diterima bagi arahan umum tertentu, tetapi tidak disenaraikan sebagai pilihan lain di sini.', ['mpm2022']),
    'stack': ('Arahan meminta jumlah bersama bahagian-bahagian yang membentuknya. Bar komponen mengekalkan jumlah dan pecahan dalam satu bar bagi setiap kategori/tempoh.', ['mpm2019', 'mpm2013']),
    'area': ('Komponen yang saling melengkapi membentuk jumlah sepanjang masa. Graf garis komponen sesuai; graf bar komponen ialah alternatif bagi arahan umum tertentu, tetapi tidak disenaraikan sebagai pilihan lain.', ['mpm2019', 'mpm2014']),
    'combo': ('Dua ukuran berlainan unit perlu dipaparkan bersama. Siri bar dibandingkan secara berasingan, manakala ukuran lain diwakili garis dengan skala yang sesuai.', ['melaka2024']),
    'combo_stack': ('Jumlah dan pecahan bagi ukuran pertama dipaparkan secara komponen; ukuran kedua yang berlainan unit dipaparkan sebagai garis. Kedua-dua tugas perlu dikekalkan.', ['mpm2021']),
    'pyramid': ('Dua kumpulan utama yang berpasangan menggunakan unit sama, dengan siri kategori/tempoh di setiap sisi. Nilai siri dibandingkan berasingan, bukan ditindankan menjadi jumlah.', ['mpm2015', 'mpm2016', 'seminar2024']),
    'pyramid_stack': ('Dua kumpulan berpasangan menggunakan unit sama. Jumlah setiap kumpulan dipecahkan kepada komponen yang boleh ditambah, lalu sesuai dipaparkan bertindan pada dua sisi.', ['seminar2024', 'media-guide']),
    'age': ('Dua kumpulan dibandingkan mengikut selang umur berurutan yang sama lebar. Selang kelas berangka itu membezakan histogram piramid daripada bar untuk kategori diskret.', ['penanti2021', 'publisher-guide']),
    'diverge': ('Nilai perubahan atau baki mempunyai tanda positif dan negatif. Bar memesong memaparkan kedua-dua arah berbanding garis sifar; dua nilai asal tidak semestinya perlu diplot.', ['forest2023']),
    'diverge_line': ('Siri masa berkala mengandungi nilai positif dan negatif. Garis memesong menunjukkan laluan siri yang melintasi aras sifar; ini bukan peratus bahagian daripada jumlah.', ['melaka2024']),
    'pie': ('Satu jumlah pada satu masa dibahagikan kepada bahagian yang saling melengkapi. Satu carta pai memaparkan komposisi itu.', ['mpm2016', 'mpm-syllabus']),
    'pies': ('Komposisi satu pengelasan dibandingkan antara dua masa atau dua kumpulan keseluruhan. Carta pai berbanding memerlukan pai berasingan, bukan dua pengelasan pada satu tong.', ['mpm2016', 'mpm2019']),
    'tier': ('Satu populasi dan satu masa mempunyai dua pengelasan yang masing-masing merujuk jumlah keseluruhan sama. Carta pai bertingkat memaparkan kedua-dua pengelasan; ini bukan perbandingan dua tahun.', ['mpm2015', 'penanti2021']),
}
SOURCES = {
    'mpm-syllabus': {'title': 'MPM: Sukatan Pengajian Am dimurnikan, kohort 2026', 'url': 'https://www.mpm.edu.my/stpm/sukatan-pelajaran-peperiksaan-stpm-yang-dimurnikan/category/900-pengajian-am-2', 'locator': 'Sukatan PDF hlm bercetak 18–19: teks linear kepada media bukan linear', 'authority': 'official'},
    'mpm2013': {'title': 'MPM Laporan Penggal 2 2013', 'url': 'https://www.mpm.edu.my/sumber/penerbitan/laporan-peperiksaan-stpm-dan-muet/2013?download=40:laporan-peperiksaan-stpm-penggal-2', 'locator': 'Pengajian Am, Bahagian B soalan 5: alternatif bar/garis komponen', 'authority': 'official'},
    'mpm2014': {'title': 'MPM Laporan Penggal 2 2014', 'url': 'https://portal.mpm.edu.my/sumber/penerbitan/laporan-peperiksaan-stpm-dan-muet/2014?download=44:laporan-peperiksaan-stpm-penggal-2', 'locator': 'Bahagian B soalan 5–6: komponen dan piramid', 'authority': 'official'},
    'mpm2015': {'title': 'MPM Laporan Penggal 2 2015', 'url': 'https://www.mpm.edu.my/sumber/penerbitan/laporan-peperiksaan-stpm-dan-muet/2015?download=30:laporan-peperiksaan-stpm-penggal-2', 'locator': 'Hlm bercetak 85–86, Bahagian B 5–6: piramid kompaun dan pai bertingkat', 'authority': 'official'},
    'mpm2016': {'title': 'MPM Laporan Penggal 2 2016', 'url': 'https://www.mpm.edu.my/en/sumber/penerbitan/laporan-peperiksaan-stpm-dan-muet/2016?download=25:laporan-peperiksaan-stpm-penggal-2', 'locator': 'Hlm bercetak 94, Bahagian B 5–6: pai berbanding dan bar piramid/cermin', 'authority': 'official'},
    'mpm2019': {'title': 'MPM Laporan STPM 2019 Pengajian Am', 'url': 'https://portal.mpm.edu.my/en/sumber/penerbitan/laporan-peperiksaan-stpm-dan-muet/2019?download=207:900-pengajian-am', 'locator': 'Semester 2, hlm 10: bar/garis komponen dan pai bandingan', 'authority': 'official'},
    'mpm2021': {'title': 'MPM Laporan STPM 2021 Pengajian Am', 'url': 'https://mpmweb.mpm.edu.my/en/sumber/penerbitan/laporan-peperiksaan-stpm-dan-muet/2021?download=307:900-pengajian-am-laporan-peperiksaan', 'locator': 'Semester 2, hlm 10–11: bar komponen bersama satu garis; alternatif kompaun', 'authority': 'official'},
    'mpm2022': {'title': 'MPM Laporan STPM 2022 Pengajian Am', 'url': 'https://portal.mpm.edu.my/en/sumber/penerbitan/laporan-peperiksaan-stpm-dan-muet/2022?download=334:900-pengajian-am', 'locator': 'Semester 2, hlm 10–11: garis kompaun dan alternatif bar kompaun walaupun arahan menyebut pola perubahan', 'authority': 'official'},
    'melaka2024': {'title': 'Percubaan Negeri Melaka 2024 Set 2, salinan skema awam', 'url': 'https://www.scribd.com/document/761807450/PA-Melaka-2024-Set-2', 'locator': 'Bahagian B soalan 5: garis memesong; soalan 6: gabungan dua unit', 'authority': 'trial-copy; not official MPM'},
    'forest2023': {'title': 'Kolej Tingkatan Enam Forest Heights Seremban, percubaan 2023', 'url': 'https://www.scribd.com/document/747228853/Trial-Sem-2-Ktefhs-2023-Skema', 'locator': 'Bahagian B soalan 5: perubahan peratus positif/negatif; soalan 6: gabungan', 'authority': 'trial-copy; not official MPM'},
    'penanti2021': {'title': 'SMK Penanti, percubaan 2021 dalam koleksi awam', 'url': 'https://anyflip.com/cstsd/ktvb/basic/151-192', 'locator': 'Hlm koleksi 153–155: histogram piramid dan carta pai tong/silinder', 'authority': 'trial-copy; not official MPM'},
    'seminar2024': {'title': 'Seminar Khas Pengajian Am 2 2024, bahan pengajaran', 'url': 'https://www.scribd.com/document/783241569/SEMINAR-KHAS-PENGAJIAN-AM-2-2024', 'locator': 'Pemilihan media: paksi piramid, komponen/kompaun, pengecualian kata kunci', 'authority': 'teaching material'},
    'media-guide': {'title': 'Panduan memilih media Pengajian Am, bahan pengajaran', 'url': 'https://id.scribd.com/document/54431964/Pengajian-Am-Kertas-2-Bahagian-D', 'locator': 'Perbezaan piramid kompaun/komponen, petunjuk dan jumlah', 'authority': 'teaching material'},
    'publisher-guide': {'title': 'N&L STPM Pengajian Am S2, panduan penerbit', 'url': 'https://anyflip.com/nnszl/grse/basic', 'locator': 'Pemilihan histogram piramid untuk selang kelas sama lebar; bar piramid bagi kategori diskret', 'authority': 'publisher teaching reference'},
}

# Each directive and its specific reasoning are editorially written. The prompt
# carries the needed structure: no missing passage/data has to be guessed.
ITEMS = []
def add(kind, directive, clue):
    ITEMS.append((kind, directive, clue))

# Comparison of separate series (not a stacked whole).
add('bar', 'Berdasarkan maklumat dalam petikan, sediakan graf bagi membandingkan bilangan perpustakaan awam, perpustakaan desa dan perpustakaan bergerak di negeri-negeri terpilih pada tahun 2023. Setiap jenis perpustakaan hendaklah dibandingkan secara berasingan.', 'Tiga jenis perpustakaan ialah siri perbandingan mengikut negeri; jumlah gabungannya tidak diminta.')
add('bar', 'Dengan menggunakan maklumat yang diberikan, sediakan graf untuk menunjukkan kuantiti beras dan jagung yang dikeluarkan di empat daerah pada tahun 2022 dalam unit tan metrik. Perbandingan setiap tanaman antara daerah hendaklah jelas.', 'Kedua-dua tanaman menggunakan unit sama dan dibandingkan secara berasingan bagi kategori daerah.')
add('bar', 'Berdasarkan petikan, sediakan graf bagi membandingkan nilai jualan perabot kayu dan perabot logam di Malaysia pada tahun 2018, 2020 dan 2022. Nilai setiap jenis jualan ditunjukkan secara berasingan, bukan sebagai jumlah bertindan.', 'Pemisahan nilai mengikut jenis dan tahun menyokong bar berkelompok; komponen bertindan tidak diminta.')
add('single_bar', 'Sediakan graf yang sesuai untuk membandingkan kadar penyertaan kursus digital bagi tiga daerah pada tahun 2024. Kadar setiap daerah dikira daripada jumlah penduduk daerah masing-masing.', 'Hanya satu kadar bagi setiap daerah; kadar berlainan penyebut juga tidak membentuk satu jumlah 100%.')
add('bar', 'Dengan merujuk petikan, sediakan graf untuk membandingkan bilangan pengguna bas dan rel di bandar-bandar terpilih pada satu hari bekerja. Seorang pengguna boleh menggunakan kedua-dua perkhidmatan.', 'Kumpulan boleh bertindih; menjumlahkannya sebagai satu keseluruhan atau satu pai akan mengelirukan.')
add('bar', 'Berdasarkan maklumat yang diberikan, bandingkan nilai pelaburan diluluskan bagi industri makanan, tekstil dan perabot di dua negeri pada tahun 2023 menggunakan graf. Setiap industri dinilai secara tersendiri.', 'Satu ukuran wang dibandingkan antara kategori industri dan negeri, tanpa tugas memaparkan jumlah berkomponen.')
add('bar', 'Sediakan graf untuk menunjukkan perbandingan bilangan permohonan kursus sains dan kursus sastera di tiga kolej pada tahun 2021. Kedua-dua siri hendaklah dikekalkan berasingan bagi setiap kolej.', 'Terdapat dua siri bagi kategori kolej, bukan dua unit yang memerlukan graf gabungan.')
add('bar', 'Berdasarkan petikan, sediakan graf perbandingan indeks kepuasan bagi perkhidmatan air, elektrik dan internet di lima daerah pada tahun 2024. Indeks menggunakan skala yang sama.', 'Indeks perkhidmatan dibandingkan pada satu masa; indeks itu bukan bahagian yang boleh ditambah menjadi jumlah.')
add('single_bar', 'Sediakan graf bagi membandingkan peratus rumah yang mempunyai internet di enam negeri pada tahun 2023. Penyebut peratus ialah jumlah rumah dalam negeri masing-masing.', 'Satu peratus diberikan bagi setiap negeri, bukan beberapa siri; enam kadar berlainan penyebut bukan komposisi satu pai.')
add('bar', 'Dengan menggunakan petikan, sediakan graf untuk membandingkan bilangan lawatan ke muzium A, B dan C pada tahun 2019 dan 2023. Fokusnya ialah perbandingan siri, bukan jumlah semua muzium.', 'Arahan mengekalkan siri muzium berasingan pada dua tahun; bilangan tahun sahaja tidak menentukan carta pai.')

# Time-series comparison. Equivalent bar alternatives must not be distractors.
add('line', 'Berdasarkan maklumat dalam petikan, sediakan graf yang menunjukkan pola bilangan penumpang feri bagi tiga laluan di Malaysia dari tahun 2018 hingga tahun 2023.', 'Setiap laluan ialah siri masa berasingan; arahan tidak meminta jumlah penumpang semua laluan.')
add('line', 'Sediakan graf bagi menunjukkan arah aliran kadar penggunaan internet dalam kalangan tiga kumpulan pekerjaan dari tahun 2019 hingga tahun 2024. Kadar dikira secara berasingan bagi setiap kumpulan.', 'Arah aliran beberapa kadar kumpulan perlu dibandingkan, bukannya ditambah secara kumulatif.')
add('line', 'Dengan menggunakan maklumat dalam petikan, sediakan graf bagi memperlihatkan turun naik harga purata tiga jenis sayur di Malaysia sepanjang enam bulan pertama tahun 2024.', 'Tiga harga dalam unit sama membentuk beberapa garis masa; harga tidak membentuk bahagian satu jumlah.')
add('line', 'Berdasarkan petikan, sediakan graf yang menunjukkan pola pengeluaran tiga jenis minuman di Malaysia dari tahun 2017 hingga tahun 2022 dalam unit juta liter, dengan setiap jenis dikekalkan sebagai siri tersendiri.', 'Kuantiti bagi beberapa produk diplot berasingan mengikut masa; tiada ukuran wang atau unit kedua.')
add('line', 'Sediakan graf bagi menunjukkan unjuran kadar penyertaan latihan bagi kumpulan belia, dewasa dan warga emas dari tahun 2025 hingga tahun 2029. Penyebut kadar berbeza mengikut kumpulan.', 'Unjuran beberapa siri kadar sesuai dibandingkan sepanjang masa; kadar itu bukan pecahan satu keseluruhan.')
add('single_line', 'Berdasarkan maklumat yang diberi, sediakan graf bagi menunjukkan arah aliran jumlah keseluruhan nilai simpanan semua koperasi dari tahun 2016 hingga tahun 2021. Hanya satu nilai keseluruhan bagi setiap tahun diminta, tanpa pecahan mengikut koperasi.', 'Jumlah yang diminta ialah satu siri tahunan; tiada pecahan koperasi untuk ditindankan atau dibandingkan sebagai beberapa garis.')
add('line', 'Sediakan graf yang menunjukkan pergerakan indeks pengeluaran industri makanan, pakaian dan perabot di Malaysia secara tahunan dari tahun 2018 hingga tahun 2024.', 'Beberapa indeks dibandingkan mengikut masa dan tidak bermakna jika ditambah sebagai komponen jumlah.')
add('line', 'Dengan merujuk petikan, sediakan graf bagi menunjukkan pola purata masa menunggu di tiga kaunter perkhidmatan dari Januari hingga Jun 2024 dalam unit minit.', 'Purata minit setiap kaunter ialah siri berasingan; purata itu tidak membentuk jumlah masa menunggu semua pelanggan.')
add('line', 'Berdasarkan petikan, sediakan graf bagi menunjukkan pola kadar kehadiran di tiga pusat pembelajaran dari tahun 2020 hingga tahun 2024. Semua kadar berada antara 60% dengan 95%.', 'Ini kadar kehadiran positif mengikut masa, bukan kadar perubahan yang mempunyai nilai negatif; peratus sahaja bukan petunjuk graf memesong.')
add('single_line', 'Sediakan graf bagi menunjukkan arah aliran jumlah keseluruhan pengunjung tempatan ke semua taman rekreasi pada setiap bulan dari Januari hingga Disember 2023. Hanya jumlah bulanan diperlukan; pecahan mengikut taman tidak diminta.', 'Setiap bulan mempunyai satu nilai keseluruhan, maka satu siri garis menepati tugas dan tiada komponen lokasi perlu diplot.')

# Totals with additive parts.
add('stack', 'Berdasarkan maklumat dalam petikan, sediakan graf yang menunjukkan jumlah perbelanjaan pembangunan mengikut sektor pendidikan, kesihatan dan pengangkutan bagi tahun 2018, 2020 dan 2022. Ketiga-tiga sektor meliputi keseluruhan perbelanjaan dalam latihan ini.', 'Ketinggian jumlah serta sumbangan tiga sektor perlu kelihatan bersama bagi setiap tahun.')
add('stack', 'Sediakan graf bagi menunjukkan jumlah pengeluaran tenaga elektrik di tiga wilayah pada tahun 2023 dengan pecahan kepada sumber hidro, solar dan gas. Setiap unit tenaga hanya dikira dalam satu sumber.', 'Sumber tenaga ialah komponen yang saling melengkapi bagi jumlah setiap wilayah.')
add('stack', 'Dengan merujuk petikan, sediakan graf bagi menunjukkan jumlah hasil tiga koperasi pada tahun 2024 mengikut sumber yuran, jualan dan sewaan. Jumlah setiap koperasi dan pecahannya hendaklah ditunjukkan.', 'Tugasnya mengekalkan jumlah koperasi dan bahagian hasil yang membentuknya, bukan sekadar bar terpisah.')
add('stack', 'Berdasarkan maklumat yang diberikan, sediakan graf bagi menunjukkan jumlah sisa yang dikitar semula di empat bandar mengikut bahan kertas, kaca dan logam pada tahun 2022, dalam unit tan.', 'Bahan berlainan dijumlahkan dalam unit sama untuk menghasilkan jumlah kitar semula setiap bandar.')
add('stack', 'Sediakan graf yang menunjukkan jumlah pelajar bagi tiga kolej pada tahun 2023, dibahagikan kepada aliran sains dan aliran sastera. Dua aliran itu tidak bertindih dan meliputi semua pelajar.', 'Aliran sains dan sastera ialah dua bahagian sah bagi jumlah pelajar setiap kolej.')
add('stack', 'Berdasarkan petikan, tunjukkan jumlah nilai eksport tiga kumpulan produk pada tahun 2019, 2021 dan 2023 menggunakan graf yang turut mengekalkan nilai setiap kumpulan produk sebagai bahagian jumlah.', 'Jumlah keseluruhan dan sumbangan produk diperlukan serentak; unit wang sama membolehkan penambahan komponen.')
add('stack', 'Sediakan graf bagi menunjukkan jumlah jarak jalan yang diselenggara di lima daerah pada tahun 2024, dengan pecahan kepada jalan persekutuan dan jalan negeri yang tidak bertindih.', 'Dua jenis jalan membentuk jumlah jarak bagi setiap daerah; kedua-duanya menggunakan kilometer.')
add('stack', 'Dengan menggunakan petikan, sediakan graf jumlah pengunjung tahunan sebuah pusat sains dari tahun 2020 hingga tahun 2023 dengan pecahan kepada pelajar, dewasa dan warga emas. Pecahan itu meliputi semua pengunjung.', 'Komponen pengunjung perlu membina jumlah tahunan, bukan sekadar dibandingkan secara berkelompok.')
add('stack', 'Sediakan graf yang menunjukkan jumlah peruntukan setiap daerah bagi tahun 2024, dipecahkan kepada tiga projek yang saling berasingan. Arahan meminta nilai mutlak RM juta, bukan komposisi peratus.', 'Bar komponen mengekalkan nilai mutlak jumlah dan bahagian; data tidak perlu ditukar kepada sektor pai.')
add('stack', 'Berdasarkan petikan, sediakan graf bagi menunjukkan jumlah keluasan tanaman di tiga kawasan mengikut padi, jagung dan sayuran pada tahun 2023. Setiap hektar hanya dikelaskan sekali.', 'Keluasan bagi tanaman saling eksklusif boleh ditambah menjadi jumlah keluasan kawasan.')

# Cumulative line/area representation of an additive whole.
add('area', 'Dengan menggunakan petikan, sediakan graf bagi menunjukkan perubahan jumlah penumpang pengangkutan awam dari tahun 2017 hingga tahun 2023 dengan pecahan bas, rel dan feri. Setiap perjalanan hanya dimasukkan dalam satu mod.', 'Jumlah perjalanan dan sumbangan mod membentuk komponen yang boleh dijumlahkan sepanjang masa.')
add('area', 'Sediakan graf bagi menunjukkan arah aliran jumlah hasil kerajaan tempatan mengikut sumber cukai, lesen dan sewaan dari tahun 2018 hingga tahun 2024. Tiga sumber itu meliputi semua hasil.', 'Sempadan kumulatif dapat menunjukkan jumlah hasil dan perubahan sumbangan setiap sumber mengikut tahun.')
add('area', 'Berdasarkan petikan, sediakan graf bagi menunjukkan jumlah pengeluaran tenaga boleh baharu mengikut sumber hidro, solar dan biojisim dari tahun 2015 hingga tahun 2022 dalam unit GWh.', 'Tiga sumber dalam unit sama ialah bahagian jumlah tenaga, bukan siri harga atau kadar yang bebas.')
add('area', 'Sediakan graf yang menunjukkan pola jumlah perbelanjaan penyelidikan bagi sektor awam dan swasta dari tahun 2016 hingga tahun 2023. Setiap perbelanjaan dikira sekali sahaja dalam jumlah tersebut.', 'Sektor awam dan swasta membentuk jumlah tahunan yang hendak dikekalkan bersama pecahannya.')
add('area', 'Dengan merujuk petikan, sediakan graf bagi menunjukkan perkembangan jumlah kapasiti simpanan air mengikut tiga empangan dari tahun 2018 hingga tahun 2024. Semua nilai dinyatakan dalam juta meter padu.', 'Kapasiti tiga empangan ialah komponen kepada jumlah yang berubah mengikut masa.')
add('area', 'Sediakan graf bagi menunjukkan jumlah nilai jualan koperasi mengikut produk makanan, kraftangan dan pakaian dari tahun 2017 hingga tahun 2023. Fokusnya ialah jumlah dan pecahan yang saling melengkapi.', 'Tiga kumpulan jualan boleh ditindan secara kumulatif untuk mengekalkan jumlah setiap tahun.')
add('area', 'Berdasarkan maklumat dalam petikan, sediakan graf yang memperlihatkan pola jumlah penggunaan elektrik oleh sektor rumah, perdagangan dan industri dari tahun 2019 hingga tahun 2024.', 'Penggunaan tiga sektor membentuk jumlah dalam unit sama; inilah struktur komponen, bukan tiga indeks bebas.')
add('area', 'Sediakan graf bagi menunjukkan perubahan jumlah perbelanjaan program komuniti mengikut latihan, kemudahan dan pentadbiran dari tahun 2020 hingga tahun 2025. Kategori meliputi semua perbelanjaan tanpa pertindihan.', 'Arahan mengekalkan jumlah serta kategori perbelanjaan sepanjang masa; garis komponen ialah pilihan yang sesuai dalam senarai.')
add('area', 'Dengan menggunakan petikan, sediakan graf bagi menunjukkan pola jumlah keluasan hutan yang diurus oleh tiga agensi dari tahun 2014 hingga tahun 2020. Setiap kawasan hanya di bawah satu agensi.', 'Keluasan tidak bertindih, maka boleh dijumlahkan sebagai komponen keluasan keseluruhan.')
add('area', 'Sediakan graf yang menunjukkan perubahan jumlah sumbangan dana pendidikan mengikut kerajaan, syarikat dan orang awam dari tahun 2018 hingga tahun 2024, sambil mengekalkan nilai setiap penyumbang.', 'Ketiga-tiga sumber ialah bahagian jumlah dana; memplot garis bebas sahaja tidak menunjukkan sempadan kumulatif jumlah.')

# Two units: bars compare separate series, line(s) carry a different measure.
add('combo', 'Berdasarkan petikan, sediakan graf bagi membandingkan kuantiti pengeluaran buah mengikut tiga jenis dalam unit tan metrik serta menunjukkan aliran jumlah nilai jualannya dalam RM juta dari tahun 2018 hingga tahun 2023. Kuantiti setiap jenis dibandingkan secara berasingan.', 'Kuantiti buah dan nilai wang berbeza unit; bar jenis buah berasingan dipadankan dengan garis jumlah nilai jualan.')
add('combo', 'Sediakan graf yang menunjukkan bilangan pengunjung bagi tiga pusat rekreasi dan jumlah pendapatan tiket semua pusat dari tahun 2019 hingga tahun 2024. Bilangan menggunakan orang, manakala pendapatan menggunakan RM ribu.', 'Bilangan pusat dibandingkan sebagai siri bar; pendapatan keseluruhan ialah ukuran kedua untuk satu garis.')
add('combo', 'Dengan merujuk petikan, sediakan graf yang menunjukkan kuantiti pengeluaran fabrik kapas dan sintetik dalam meter serta harga purata fabrik dalam RM semeter dari tahun 2020 hingga tahun 2024. Kuantiti dua jenis tidak diminta sebagai jumlah.', 'Perbezaan meter dengan RM semeter memerlukan pemisahan ukuran, manakala kuantiti jenis dibandingkan secara kompaun.')
add('combo', 'Sediakan graf yang menunjukkan bilangan bas elektrik dan bas biasa yang beroperasi serta purata masa perjalanan dalam minit di Malaysia dari tahun 2018 hingga tahun 2023. Bilangan setiap jenis bas dikekalkan berasingan.', 'Unit buah bas dan minit tidak boleh digabungkan dalam satu jumlah atau pada satu skala nilai yang sama.')
add('combo', 'Berdasarkan petikan, sediakan graf bagi membandingkan keluasan ladang padi dan jagung dalam hektar serta menunjukkan jumlah perbelanjaan pengairan dalam RM juta dari tahun 2017 hingga tahun 2022.', 'Keluasan bagi dua tanaman dibandingkan berasingan, sementara perbelanjaan ialah siri wang pada garis.')
add('combo', 'Sediakan graf bagi menunjukkan bilangan permohonan kursus di tiga kolej serta kadar purata penempatan peserta dalam peratus dari tahun 2019 hingga tahun 2024. Bilangan permohonan bagi setiap kolej hendaklah dibandingkan secara berasingan.', 'Bilangan permohonan dan kadar penempatan ialah dua ukuran berlainan; peratus itu bukan komponen kepada bilangan.')
add('combo', 'Dengan menggunakan petikan, sediakan graf yang membandingkan kuantiti penghantaran melalui jalan raya dan rel dalam tan serta aliran kos purata penghantaran dalam RM setan dari tahun 2018 hingga tahun 2023.', 'Kuantiti bagi dua mod dipaparkan berasingan; kos seunit memerlukan garis dan skala ukuran kedua.')
add('combo', 'Sediakan graf bagi menunjukkan bilangan projek solar bumbung dan solar ladang yang diluluskan serta kapasiti penjanaan purata dalam MW dari tahun 2020 hingga tahun 2024.', 'Bilangan projek tidak boleh ditambah dengan MW; gabungan membolehkan kedua-dua ukuran dibaca bersama.')
add('combo', 'Berdasarkan petikan, sediakan graf yang menunjukkan kuantiti pengeluaran ikan kolam dan ikan sangkar secara berasingan serta jumlah nilai eksport ikan dari tahun 2017 hingga tahun 2022. Unit ialah tan metrik dan RM juta.', 'Dua siri kuantiti memerlukan perbandingan, bukan bar bertindan; nilai eksport ialah ukuran kedua.')
add('combo', 'Sediakan graf bagi membandingkan bilangan pelanggan internet fiber dan mudah alih serta purata penggunaan data setiap pelanggan dari tahun 2019 hingga tahun 2024. Ukurannya ialah ribu pelanggan dan GB.', 'Dua unit memerlukan gabungan; purata GB bukan satu bahagian yang boleh ditindan pada bilangan pelanggan.')

# Two units: additive quantity total and a separate value measure.
add('combo_stack', 'Berdasarkan petikan, sediakan graf yang menunjukkan jumlah kuantiti eksport produk makanan mengikut tiga jenis dalam tan serta aliran jumlah pendapatan eksport dalam RM juta dari tahun 2018 hingga tahun 2023.', 'Jumlah kuantiti dan pecahan jenis membentuk bar komponen; jumlah pendapatan ialah satu siri garis berlainan unit.')
add('combo_stack', 'Sediakan graf bagi menunjukkan jumlah tenaga dijana mengikut sumber hidro, solar dan gas dalam GWh serta jumlah kos penjanaan dalam RM juta dari tahun 2019 hingga tahun 2024. Ketiga-tiga sumber meliputi semua tenaga.', 'Bar perlu mengekalkan jumlah tenaga dan komponennya; kos bukan komponen tenaga dan diletakkan sebagai garis.')
add('combo_stack', 'Dengan menggunakan petikan, sediakan graf bagi menunjukkan jumlah sisa dikitar semula mengikut bahan kertas, kaca dan logam dalam tan serta jumlah hasil jualannya dalam RM ribu dari tahun 2020 hingga tahun 2024.', 'Bahan kitar semula membentuk satu jumlah kuantiti tahunan; hasil jualan memerlukan ukuran wang yang berasingan.')
add('combo_stack', 'Sediakan graf yang menunjukkan jumlah penumpang mengikut mod bas, rel dan feri serta jumlah hasil tambang dari tahun 2018 hingga tahun 2023. Jumlah penumpang dalam ribu orang dan hasil dalam RM juta.', 'Pecahan penumpang diminta bersama jumlahnya, maka bahagian bar bersifat komponen; hasil tambang diwakili garis.')
add('combo_stack', 'Berdasarkan petikan, sediakan graf jumlah pengeluaran tiga jenis pakaian dalam ribu helai dan jumlah nilai jualan dalam RM juta dari tahun 2017 hingga tahun 2022. Semua jenis pakaian hendaklah kekal sebagai pecahan jumlah pengeluaran.', 'Nilai mutlak kuantiti ditindankan mengikut jenis, manakala nilai wang tidak boleh ditambah ke dalam timbunan kuantiti.')
add('combo_stack', 'Sediakan graf bagi menunjukkan jumlah penggunaan air mengikut sektor rumah, perdagangan dan industri dalam juta liter serta jumlah hasil kutipan bil dalam RM juta dari tahun 2019 hingga tahun 2024.', 'Sektor penggunaan saling melengkapi kepada jumlah air; kutipan bil ialah ukuran kedua untuk garis.')
add('combo_stack', 'Dengan merujuk petikan, sediakan graf jumlah buku diterbitkan mengikut kategori sains, sastera dan rujukan dalam ribu naskhah serta jumlah hasil penerbitan dalam RM juta dari tahun 2018 hingga tahun 2023.', 'Jumlah naskhah memerlukan pecahan berkomponen; hasil penerbitan diwakili ukuran wang, bukan satu lagi komponen naskhah.')
add('combo_stack', 'Sediakan graf yang menunjukkan jumlah kapasiti pengangkutan mengikut mod darat, laut dan udara dalam tan serta jumlah perbelanjaan operasi dalam RM juta dari tahun 2020 hingga tahun 2024.', 'Tiga mod membentuk jumlah kapasiti dalam satu unit, sementara perbelanjaan dipaparkan pada ukuran berbeza.')
add('combo_stack', 'Berdasarkan petikan, sediakan graf jumlah keluasan projek hijau mengikut taman, hutan bandar dan kebun komuniti dalam hektar serta jumlah peruntukan dalam RM juta bagi tahun 2018 hingga tahun 2023.', 'Bar komponen mengekalkan jumlah hektar dan pecahan projek; garis mewakili peruntukan wang.')
add('combo_stack', 'Sediakan graf bagi menunjukkan jumlah eksport buah-buahan mengikut tiga jenis dalam tan dan jumlah pendapatan eksport dalam RM juta. Arahan meliputi lima tahun dan meminta jumlah kuantiti ditunjukkan bersama pecahan setiap jenis.', 'Kehendak jumlah bersama bahagian menentukan komponen pada bar; dua unit menentukan bentuk gabungan.')

# Paired groups, categorical comparison and multiple periods.
add('pyramid', 'Berdasarkan maklumat dalam petikan, sediakan graf yang sesuai untuk menunjukkan bilangan pekerja sektor formal swasta mengikut jantina dan sektor ekonomi di Malaysia pada tahun 2018 dan tahun 2022. Bilangan bagi setiap sektor hendaklah dibandingkan secara berasingan.', 'Lelaki dan perempuan ialah pasangan utama, sektor ekonomi ialah kategori dan terdapat dua tahun; siri dibandingkan berasingan pada dua sisi.')
add('pyramid', 'Sediakan graf bagi menunjukkan bilangan peserta latihan bandar dan luar bandar mengikut jenis kursus di Malaysia pada tahun 2020 dan tahun 2023. Bilangan setiap jenis kursus hendaklah dibandingkan secara berasingan.', 'Bandar dan luar bandar menjadi dua sisi, manakala kursus dan tahun menjadi siri perbandingan.')
add('pyramid', 'Dengan menggunakan petikan, sediakan graf bilangan pengunjung tempatan dan antarabangsa mengikut taman rekreasi pada tahun 2019, 2021 dan 2023, tanpa menindan jumlah semua taman.', 'Dua kumpulan pengunjung mempunyai unit orang yang sama dan dibandingkan mengikut kategori serta tahun.')
add('pyramid', 'Sediakan graf yang menunjukkan nilai permohonan dana diterima dan dana diluluskan mengikut jenis projek pada tahun 2021 dan tahun 2023. Kedua-dua ukuran dinyatakan dalam RM juta.', 'Permohonan diterima dan diluluskan ialah pasangan dalam unit sama; tiada sebab menggunakan dua unit seperti graf gabungan.')
add('pyramid', 'Berdasarkan petikan, sediakan graf bilangan pelajar lelaki dan perempuan mengikut bidang pengajian bagi tahun 2018 dan tahun 2022. Nilai bidang dikekalkan berasingan untuk setiap tahun.', 'Pasangan jantina, kategori bidang dan dua tahun memerlukan struktur perbandingan piramid, bukan histogram umur.')
add('pyramid', 'Sediakan graf bagi membandingkan nilai jualan dalam talian dan jualan di kedai mengikut jenis produk pada tahun 2020 dan tahun 2024. Semua nilai menggunakan RM ribu dan bukan jumlah bertindan.', 'Dua saluran jualan ialah pasangan utama; produk dan tahun membezakan siri pada kedua-dua sisi.')
add('pyramid', 'Dengan merujuk petikan, sediakan graf bilangan pelanggan prabayar dan pascabayar mengikut syarikat telekomunikasi pada tahun 2019 dan tahun 2023.', 'Pasangan prabayar/pascabayar menggunakan unit sama; kategori syarikat bukan selang kelas umur yang bersambung.')
add('pyramid', 'Sediakan graf bagi menunjukkan kuantiti produk gred premium dan gred biasa mengikut kilang pada tahun 2021 dan tahun 2024 dalam tan. Nilai setiap kilang dan tahun hendaklah dapat dibandingkan.', 'Dua gred membentuk pasangan untuk cerminan; kilang dan dua tahun ialah kategori perbandingan.')
add('pyramid', 'Berdasarkan maklumat yang diberikan, sediakan graf bilangan pengguna kemudahan awam bandar dan luar bandar mengikut negeri bagi tahun 2018 dan tahun 2022. Jumlah semua negeri tidak diminta.', 'Dua kumpulan lokasi menggunakan unit bilangan sama, dengan negeri dan tahun yang perlu dikekalkan secara berasingan.')
add('pyramid', 'Sediakan graf bagi membandingkan nilai peruntukan dimohon dan nilai diluluskan mengikut agensi pada tahun 2020 dan tahun 2023. Kedua-duanya dalam RM juta dan tidak diminta sebagai pecahan satu jumlah.', 'Nilai dimohon dan diluluskan dibandingkan sebagai pasangan; menambah kedua-duanya menjadi satu jumlah adalah tidak menepati tugas.')

# Explicit paired totals and additive parts; not simply any gender question.
add('pyramid_stack', 'Berdasarkan petikan, sediakan graf yang menunjukkan jumlah pekerja lelaki dan jumlah pekerja perempuan mengikut sektor ekonomi bagi tahun 2020 dan tahun 2023. Setiap jumlah jantina hendaklah dipaparkan bersama pecahan sektor yang saling berasingan.', 'Dua jantina ialah dua sisi; sektor membentuk jumlah pada setiap sisi dan perlu ditindankan sebagai komponen.')
add('pyramid_stack', 'Sediakan graf jumlah peserta bandar dan luar bandar dari tahun 2021 hingga tahun 2023 dengan pecahan kepada tiga kursus yang tidak bertindih. Jumlah setiap kumpulan dan bahagian kursus mesti kelihatan bersama.', 'Piramid mengekalkan pasangan bandar/luar bandar, sementara komponen mengekalkan jumlah dan pecahan kursus.')
add('pyramid_stack', 'Dengan menggunakan petikan, sediakan graf jumlah nilai jualan koperasi bandar dan koperasi luar bandar bagi tahun 2020 dan tahun 2024, dipecahkan kepada makanan, pakaian dan kraftangan. Semua nilai dalam RM ribu.', 'Dua jenis lokasi dipasangkan; kategori produk ialah bahagian yang membina jumlah jualan setiap lokasi.')
add('pyramid_stack', 'Sediakan graf jumlah pengunjung tempatan dan jumlah pengunjung asing bagi tahun 2019, 2021 dan 2023 dengan pecahan mengikut tiga pusat pameran yang tidak bertindih. Kedua-dua jumlah dan pecahannya perlu ditunjukkan.', 'Kumpulan pengunjung menggunakan unit sama pada dua sisi; pecahan pusat membentuk timbunan bagi jumlah masing-masing.')
add('pyramid_stack', 'Berdasarkan petikan, sediakan graf jumlah peruntukan dimohon dan jumlah peruntukan diluluskan pada tahun 2021 dan tahun 2024, dengan pecahan kepada tiga projek bagi setiap jumlah. Nilai projek saling melengkapi dan menggunakan RM juta.', 'Permohonan dan kelulusan ialah pasangan, manakala tiga projek membina jumlah setiap pasangan; ini memerlukan komponen, bukan bar siri berasingan.')

# Continuous equal-width age classes.
add('age', 'Sediakan graf bilangan penduduk lelaki dan perempuan pada tahun 2023 mengikut selang umur 20–24, 25–29, 30–34, 35–39 dan 40–44 tahun.', 'Umur ialah selang kelas lima tahun yang seragam dan berurutan, dengan jantina pada dua sisi.')
add('age', 'Berdasarkan petikan, sediakan graf bilangan peserta lelaki dan perempuan mengikut kelas umur 30–34 hingga 55–59 tahun, dengan setiap kelas merangkumi lima tahun dan tiada jurang kelas, bagi tahun 2024.', 'Paksi kategori menggunakan kelas umur berurutan sama lebar, bukan nama negeri atau bidang kursus.')
add('age', 'Dengan merujuk petikan, sediakan graf bilangan pekerja tempatan dan pekerja asing pada tahun 2022 mengikut selang umur 20–24, 25–29, 30–34 dan 35–39 tahun.', 'Dua kumpulan pekerja dipasangkan dalam kelas umur berterusan yang sama lebar; jantina bukan syarat wajib bagi piramid umur.')
add('age', 'Sediakan graf bilangan pencarum lelaki dan perempuan pada tahun 2021 mengikut kelas umur lima tahun yang berurutan, bermula 25–29 tahun dan berakhir 50–54 tahun.', 'Kelas umur, bukannya bilangan tahun pemerhatian, menentukan sifat histogram piramid ini.')
add('age', 'Berdasarkan maklumat dalam petikan, sediakan graf bilangan pengguna bandar dan luar bandar pada tahun 2024 mengikut kumpulan umur 15–19, 20–24, 25–29, 30–34 dan 35–39 tahun.', 'Kumpulan bandar/luar bandar ialah pasangan, manakala selang umur seragam menyokong histogram piramid.')

# Positive/negative values: categorical periods versus a regular time series.
add('diverge', 'Berdasarkan petikan, sediakan graf peratus perubahan pengeluaran komoditi terpilih antara tahun 2020 dengan tahun 2021. Terdapat komoditi yang meningkat dan komoditi yang menurun.', 'Satu kadar perubahan setiap komoditi boleh positif atau negatif; dua tahun asal digunakan untuk pengiraan, bukan dua bar nilai asal.')
add('diverge', 'Sediakan graf bagi menunjukkan peratus perubahan bilangan peserta mengikut kolej antara tempoh 2018–2019 dengan tempoh 2020–2021. Terdapat kenaikan serta penurunan dalam kedua-dua tempoh.', 'Kategori kolej dengan dua kadar perubahan memerlukan bar positif/negatif berkelompok, bukan garis masa nilai bilangan asal.')
add('diverge', 'Dengan merujuk petikan, sediakan graf imbangan perdagangan Malaysia dengan negara-negara terpilih pada tahun 2023. Sesetengah negara mencatat lebihan dan sesetengahnya defisit.', 'Baki eksport tolak import boleh berada di kedua-dua sisi sifar; negara ialah kategori, bukan siri tahun berterusan.')
add('diverge', 'Sediakan graf peratus perubahan nilai jualan tiga kategori produk antara tahun 2021 dengan tahun 2022, dengan nilai +8%, -5% dan +3% yang dinyatakan dalam petikan.', 'Tanda positif/negatif menunjukkan arah perubahan, bukannya bahagian satu keseluruhan 100%.')
add('diverge', 'Berdasarkan petikan, sediakan graf perubahan bersih bilangan ahli koperasi mengikut daerah pada tahun 2024. Ada daerah bertambah ahli dan ada daerah berkurang ahli.', 'Pertambahan dan pengurangan bersih perlu diletakkan berbanding sifar; data ini bukan komposisi satu pai.')
add('diverge_line', 'Sediakan graf yang memperlihatkan arah aliran kadar pertumbuhan pengeluaran Malaysia bagi setiap tahun dari 2018 hingga 2024. Kadar bergerak antara nilai positif dengan nilai negatif.', 'Siri tahunan berkala melintasi sifar; garis memesong mengekalkan kesinambungan masa serta arah pertumbuhan.')
add('diverge_line', 'Dengan menggunakan petikan, sediakan graf yang menunjukkan turun naik imbangan dagangan bulanan dari Januari hingga Disember 2023, meliputi bulan lebihan dan bulan defisit.', 'Imbangan bulanan ialah siri masa dengan nilai di atas dan di bawah sifar, bukan dua kategori kumpulan yang perlu dicerminkan.')
add('diverge_line', 'Berdasarkan petikan, sediakan graf pola kadar pertumbuhan tiga sektor pada setiap suku tahun 2022 hingga 2024. Sebahagian kadar positif dan sebahagian negatif.', 'Siri masa berkala setiap sektor perlu menunjukkan laluan melintasi sifar; bukan komponen yang boleh ditambah menjadi 100%.')
add('diverge_line', 'Sediakan graf pergerakan indeks perubahan bulanan bagi tiga perkhidmatan sepanjang tahun 2024. Indeks perubahan boleh berada di atas atau di bawah nilai sifar.', 'Garis memesong sesuai dalam senarai kerana nilai perubahan bagi siri masa boleh positif dan negatif.')
add('diverge_line', 'Dengan merujuk petikan, sediakan graf arah aliran pertambahan bersih pelanggan bagi setiap bulan dari Januari hingga Jun 2024. Terdapat bulan pertambahan dan bulan pengurangan bersih.', 'Paksi masa berterusan dan nilai bersih bertanda memerlukan siri yang boleh melintasi aras sifar.')

# Circular composition: one whole, compared wholes, or two classifications.
add('pie', 'Berdasarkan petikan, sediakan carta yang menunjukkan komposisi perbelanjaan sebuah program pendidikan pada tahun 2024 mengikut latihan, bahan, pengangkutan dan pentadbiran. Bahagian itu meliputi keseluruhan perbelanjaan.', 'Satu program, satu tahun dan satu pengelasan yang lengkap membentuk satu keseluruhan.')
add('pie', 'Sediakan carta yang menunjukkan bahagian sumbangan empat sumber kepada keseluruhan dana perpustakaan pada tahun 2023. Jumlah peratus sumbangan keempat-empat sumber ialah 100%.', 'Sumbangan empat sumber ialah pecahan satu jumlah pada satu masa; satu pai mencukupi.')
add('pie', 'Dengan menggunakan maklumat dalam petikan, sediakan carta yang menunjukkan komposisi penggunaan ruang sebuah pusat komuniti pada tahun 2024 mengikut empat fungsi yang tidak bertindih.', 'Ruang dikelaskan sekali sahaja kepada satu daripada empat fungsi, maka membentuk komposisi satu keseluruhan.')
add('pie', 'Sediakan carta bagi menunjukkan pembahagian keseluruhan hasil sebuah koperasi mengikut tiga sumber pada tahun 2022. Tiada pengelasan kedua atau tahun kedua diminta.', 'Satu pengelasan bagi satu jumlah memerlukan satu pai; carta berbanding dan bertingkat membawa tugas tambahan yang tidak diminta.')
add('pies', 'Berdasarkan petikan, sediakan carta untuk membandingkan komposisi jumlah guna tenaga mengikut tiga sektor ekonomi pada tahun 2018 dan tahun 2023. Setiap tahun membentuk keseluruhan tersendiri.', 'Satu pengelasan sektor dibandingkan antara dua tahun, maka perlu dua pai bagi dua keseluruhan.')
add('pies', 'Sediakan carta yang membandingkan bahagian setiap jenis perbelanjaan dalam jumlah perbelanjaan bandar A dengan bandar B pada tahun 2024. Setiap bandar mempunyai jumlahnya sendiri.', 'Dua bandar menggantikan dua tahun sebagai dua keseluruhan yang hendak dibandingkan.')
add('pies', 'Dengan menggunakan petikan, sediakan carta bagi membandingkan komposisi nilai eksport mengikut tiga produk pada tahun 2020 dan tahun 2024. Komposisi setiap tahun dikira daripada jumlah eksport tahun berkenaan.', 'Dua komposisi tahunan bagi pengelasan produk yang sama memerlukan carta pai berbanding, bukan dua pengelasan satu tong.')
add('tier', 'Berdasarkan petikan, sediakan carta yang menunjukkan semua peserta kursus pada tahun 2024 mengikut bidang latihan dan juga mengikut jantina. Kedua-dua pengelasan merujuk kumpulan peserta dan jumlah keseluruhan yang sama.', 'Bidang dan jantina ialah dua cara mengelaskan satu kumpulan pada satu masa, bukan perbandingan dua kumpulan keseluruhan.')
add('tier', 'Sediakan carta bagi menunjukkan semua graduan sebuah kolej pada tahun 2023 mengikut status selepas tamat pengajian dan mengikut jantina. Jumlah semua status sama dengan jumlah kedua-dua jantina.', 'Dua pengelasan bebas merujuk populasi graduan sama; carta bertingkat mengekalkan kedua-duanya.')
add('tier', 'Dengan merujuk petikan, sediakan carta yang menunjukkan keseluruhan jualan sebuah perusahaan pada tahun 2024 mengikut jenis produk dan juga mengikut saluran jualan. Jumlah nilai bagi kedua-dua pengelasan adalah sama.', 'Produk dan saluran ialah dua pengelasan terhadap nilai jualan sama pada satu tahun, bukannya komposisi dua tahun untuk dibandingkan.')


def build():
    assert len(ITEMS) == 100
    rng = random.Random(20261026)
    questions = []
    # Interleave categories so neighbouring items do not reveal the answer type.
    queues = {kind: [x for x in ITEMS if x[0] == kind] for kind in LABELS}
    ordered = []
    while any(queues.values()):
        kinds = [kind for kind, values in queues.items() if values]
        rng.shuffle(kinds)
        for kind in kinds:
            ordered.append(queues[kind].pop(0))
    positions = [0, 1, 2, 3] * 25
    rng.shuffle(positions)
    for i, (kind, directive, clue) in enumerate(ordered, 1):
        accepted = {kind}
        if kind == 'single_line': accepted.add('single_bar')
        if kind in ['bar', 'line']: accepted |= {'bar', 'line'}
        if kind in ['stack', 'area']: accepted |= {'stack', 'area'}
        if kind == 'age': accepted.add('pyramid') # Avoid a disputed broad synonym as a distractor.
        if kind in ['diverge', 'diverge_line']:
            accepted |= {'diverge', 'diverge_line'} # Some tasks accept a different valid drawing convention.
        excluded = set(accepted)
        if kind in ['pie', 'pies']:
            # Do not turn another useful representation of composition into a
            # distractor merely because the exercise's directive asks for carta.
            excluded |= {'bar', 'line', 'stack', 'area', 'single_bar', 'single_line'}
        pool = [k for k in LABELS if k not in excluded]
        # Keep the nearest genuinely wrong subtype present where possible.
        nearest = {'single_bar':'bar','single_line':'line',
                   'bar':'stack','line':'area','stack':'bar','area':'line',
                   'combo':'combo_stack','combo_stack':'combo',
                   'pyramid':'pyramid_stack','pyramid_stack':'pyramid',
                   'age':'pyramid_stack','diverge':'bar','diverge_line':'line',
                   'pie':'pies','pies':'tier','tier':'pies'}[kind]
        pool.remove(nearest)
        distractors = [nearest] + rng.sample(pool, 2)
        rng.shuffle(distractors)
        correct = positions[i - 1]
        option_keys = distractors[:]
        option_keys.insert(correct, kind)
        assert len(set(option_keys) & accepted) == 1
        rule, sources = RULES[kind]
        explanation = clue + ' ' + rule
        if kind in ['bar', 'stack']:
            explanation += ' Pilihan setara berasaskan garis tidak dijadikan pengganggu dalam item ini.'
        questions.append(dict(id=f's2-01-q{i:03}',topicId='topic-s2-01',
            questionText='Baca arahan latihan berikut:\n\n“'+directive+'”\n\nAntara pilihan berikut, apakah jenis media yang sesuai?',
            options=[LABELS[k] for k in option_keys],correctOptionIndex=correct,
            explanation=explanation,shuffleOptions=True,sortOrder=i,
            mediaKind=kind,optionMediaKeys=option_keys,acceptedMediaKeys=sorted(accepted),
            decisiveClue=clue,sourceKeys=sources,origin='original practice directive'))
    assert len({q['questionText'] for q in questions}) == 100
    assert Counter(q['correctOptionIndex'] for q in questions) == Counter({0:25,1:25,2:25,3:25})
    for q in questions:
        assert len(q['options']) == len(set(q['options'])) == 4
        assert all(k in SOURCES for k in q['sourceKeys'])
        assert set(q['optionMediaKeys']) & set(q['acceptedMediaKeys']) == {q['mediaKind']}
    return dict(schemaVersion=1,semester=2,language='ms-MY',preparedOn='2026-10-26',
        scope='Original MCQ practice for recognising media from adapted ABK-style directives; not official STPM questions or a replacement for full graph construction.',
        dataNote='Scenarios and dates are invented for practice. No figures are claimed as official statistics. The needed data structure is stated in each directive; no unseen passage is required.',
        ambiguityPolicy='One valid answer among listed choices; acceptable equivalent media are excluded as distractors. General words such as jumlah, perubahan, peratus or jantina alone never determine every answer.',
        topics=[dict(id='topic-s2-01',code='S2-01',semester=2,
            title='Alih Bentuk Komunikasi: Kenal Pasti Graf',
            description='Latihan memilih jenis graf dan carta berdasarkan arahan, pemboleh ubah, unit, jumlah, pecahan serta pasangan kumpulan.',sortOrder=1)],
        questions=questions,sources=SOURCES)


def write():
    bank = build()
    OUT.mkdir(parents=True,exist_ok=True)
    (OUT/'question-bank.json').write_text(json.dumps(bank,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    lines = ['ALIH BENTUK KOMUNIKASI — KENAL PASTI GRAF (100 SOALAN)',
             bank['scope'],bank['dataNote'],bank['ambiguityPolicy'],'']
    for q in bank['questions']:
        lines += [q['id'],q['questionText']]
        lines += [f'{"ABCD"[i]}. {o}' for i,o in enumerate(q['options'])]
        lines += ['Jawapan: '+'ABCD'[q['correctOptionIndex']],
                  'Penerangan: '+q['explanation'],
                  'Rujukan pola: '+'; '.join(SOURCES[k]['title']+' — '+SOURCES[k]['url'] for k in q['sourceKeys']),'']
    (OUT/'question-bank.txt').write_text('\n'.join(lines)+'\n',encoding='utf-8')
    report = dict(status='PASS',questionCount=100,topicCount=1,
                  mediaCoverage=dict(Counter(q['mediaKind'] for q in bank['questions'])),
                  answerPositions=dict(Counter(q['correctOptionIndex'] for q in bank['questions'])),
                  equivalentDistractorConflicts=0,originalDirectives=True,
                  allQuestionsHaveExplanationsAndSourceKeys=True)
    (OUT/'validation.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    (ROOT/'supabase/migrations/20261026143421_seed_semester_2_abk_media_identification.sql').write_text(render_sql(bank), encoding='utf-8')
    print(json.dumps(report))


if __name__ == '__main__':
    write()
