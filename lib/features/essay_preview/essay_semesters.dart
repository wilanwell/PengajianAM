part of 'essay_pilots.dart';

List<EssayPilot> essaysForSemester(int semester) => switch (semester) {
  1 => [..._semesterOne, ..._extraSemester1],
  2 => [...essayPilots, ..._extraSemester2],
  3 => [..._semesterThree, ..._extraSemester3],
  _ => throw ArgumentError.value(semester, 'semester'),
};

final _semesterThree = [
  EssayPilot(
    's3-bencana',
    'Kerjasama bencana serantau',
    'Jelaskan manfaat kepada Malaysia daripada kerjasama dengan negara jiran dalam menghadapi bencana yang menjejaskan rantau ini.',
    EssayPattern.single,
    [
      'Punca bencana',
      'Manfaat kepada Malaysia',
      'Kos bantuan',
      'Tindakan keluarga',
    ],
    {1},
    'Setiap isi perlu menunjukkan faedah yang diterima Malaysia melalui kerjasama rentas sempadan.',
    ['Manfaat kepada Malaysia'],
    'Keempat-empat isi menerangkan manfaat kerjasama serantau.',
    [
      idea(
        'Data cuaca negara jiran membolehkan Malaysia mengeluarkan amaran lebih awal.',
        0,
        'amaran',
      ),
      distractor(
        'Hujan berpanjangan boleh menyebabkan banjir.',
        'Ini menerangkan punca bencana.',
      ),
      idea(
        'Bantuan peralatan dari negara jiran menambah kapasiti menyelamat Malaysia.',
        0,
        'kapasiti',
      ),
      idea(
        'Latihan bersama meningkatkan kemahiran pasukan penyelamat Malaysia.',
        0,
        'kemahiran',
      ),
      distractor(
        'Keluarga menyediakan beg kecemasan di rumah.',
        'Tindakan keluarga ini tidak menjelaskan manfaat kerjasama antara negara.',
      ),
      idea(
        'Laluan bantuan yang dipersetujui bersama mempercepat penghantaran bekalan ke kawasan terputus hubungan.',
        0,
        'laluan',
      ),
      idea(
        'Perkongsian kos pemantauan serantau mengurangkan beban kewangan Malaysia.',
        0,
        'kos',
      ),
    ],
    ideaCount: 4,
  ),
  EssayPilot(
    's3-laut',
    'Pencemaran laut serantau',
    'Huraikan bagaimana perkongsian data tumpahan minyak antara Malaysia dengan negara jiran membantu mengawal pencemaran laut. Jelaskan juga bentuk kerjasama lain untuk tujuan yang sama.',
    EssayPattern.given,
    [
      'Kesan kepada nelayan',
      'Perkongsian data tumpahan minyak',
      'Bentuk kerjasama lain',
      'Punca kemalangan kapal',
    ],
    {1, 2},
    'Soalan menamakan satu bentuk kerjasama dan meminta bentuk lain antara Malaysia dengan negara jiran.',
    ['Perkongsian data', 'Kerjasama lain'],
    'Huraikan satu idea tentang data dan tiga bentuk kerjasama lain.',
    [
      idea(
        'Mengadakan latihan bersama untuk menyelaraskan tindak balas kru kedua-dua negara.',
        1,
        'latihan',
      ),
      idea(
        'Berkongsi data arah hanyutan minyak supaya kedua-dua negara dapat mengesan kawasan yang perlu dilindungi.',
        0,
        'data',
      ),
      distractor(
        'Pendapatan nelayan merosot apabila kawasan menangkap ikan tercemar.',
        'Ini kesan pencemaran.',
      ),
      idea(
        'Menggabungkan kapal dan peralatan kedua-dua negara bagi operasi pembersihan.',
        1,
        'aset',
      ),
      idea(
        'Menyelaraskan pemeriksaan kapal di pelabuhan untuk mencegah pelepasan minyak.',
        1,
        'periksa',
      ),
      idea(
        'Mewujudkan dana kecemasan bersama untuk membiayai operasi kawalan pencemaran.',
        1,
        'dana',
      ),
    ],
    requiredConcept: 'data',
    ideaCount: 4,
  ),
  EssayPilot(
    's3-penyeludupan',
    'Penyeludupan rentas sempadan',
    'Bincangkan cabaran yang dihadapi Malaysia dalam membanteras penyeludupan barangan merentasi sempadan serta langkah bersama negara jiran untuk mengatasinya.',
    EssayPattern.split,
    [
      'Kesan kepada peniaga',
      'Langkah bersama negara jiran',
      'Cabaran penguatkuasaan',
      'Faedah perdagangan sah',
    ],
    {1, 2},
    'Kenal pasti kesukaran membanteras penyeludupan dan tindakan yang memerlukan kerjasama Malaysia dengan negara jiran.',
    ['Cabaran', 'Langkah bersama'],
    'Untuk rangka ini, pilih dua cabaran dan dua langkah bersama.',
    [
      idea(
        'Banyak laluan tidak rasmi menyukarkan pemantauan sempadan.',
        0,
        'laluan',
      ),
      idea(
        'Menyelaraskan jadual rondaan antara agensi kedua-dua negara.',
        1,
        'rondaan',
      ),
      distractor(
        'Hasil cukai negara berkurang akibat penyeludupan.',
        'Ini kesan penyeludupan, bukan cabaran penguatkuasaan.',
      ),
      idea(
        'Sindiket menyembunyikan barangan dalam muatan sah untuk mengelak pemeriksaan.',
        0,
        'sorok',
      ),
      idea(
        'Berkongsi risikan tentang pergerakan sindiket dengan agensi negara jiran.',
        1,
        'risikan',
      ),
      idea(
        'Perbezaan prosedur siasatan melambatkan tindakan terhadap rangkaian di kedua-dua negara.',
        0,
        'prosedur',
      ),
      idea(
        'Menubuhkan pasukan siasatan bersama bagi kes yang melibatkan kedua-dua negara.',
        1,
        'siasatan',
      ),
    ],
    ideaCount: 4,
  ),
];
