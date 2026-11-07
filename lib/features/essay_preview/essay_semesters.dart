part of 'essay_pilots.dart';

List<EssayPilot> essaysForSemester(int semester) => switch (semester) {
  1 => [..._semesterOne, ..._extraSemester1],
  2 => [...essayPilots, ..._extraSemester2],
  3 => [..._semesterThree, ..._extraSemester3],
  _ => throw ArgumentError.value(semester, 'semester'),
};

final _semesterOne = [
  EssayPilot(
    's1-penipuan',
    'Penipuan dalam talian',
    'Huraikan tindakan pengguna di Malaysia untuk melindungi diri daripada penipuan ketika membeli barangan dalam talian.',
    EssayPattern.single,
    [
      'Kesan penipuan',
      'Tindakan pengguna',
      'Punca penipuan',
      'Tindakan pengendali platform',
    ],
    {1},
    'Soalan menetapkan pengguna sebagai pihak yang bertindak dan pembelian dalam talian sebagai konteks.',
    ['Tindakan pengguna'],
    'Kelima-lima isi perlu menerangkan tindakan berbeza oleh pembeli.',
    [
      idea(
        'Menyemak rekod aduan terhadap penjual sebelum membuat pesanan.',
        0,
        'penjual',
      ),
      distractor(
        'Pengendali platform menyekat akaun penjual palsu.',
        'Tindakan ini dilakukan oleh pengendali platform.',
      ),
      idea(
        'Membayar melalui saluran platform yang menyediakan perlindungan pembeli.',
        0,
        'bayar',
      ),
      idea(
        'Merahsiakan kod pengesahan walaupun diminta oleh penjual.',
        0,
        'kod',
      ),
      idea(
        'Membuka aplikasi kedai sendiri untuk mengelakkan pautan pembayaran palsu.',
        0,
        'pautan',
      ),
      distractor(
        'Mangsa kehilangan wang simpanan.',
        'Ini kesan penipuan kepada pembeli.',
      ),
      idea(
        'Membandingkan harga pasaran sebelum mempercayai tawaran yang terlalu murah.',
        0,
        'harga',
      ),
      idea(
        'Mengaktifkan had transaksi yang rendah untuk mengehadkan kerugian.',
        0,
        'had',
      ),
    ],
  ),
  EssayPilot(
    's1-warisan',
    'Warisan budaya tempatan',
    'Jelaskan bagaimana bengkel bersama penggiat seni dapat membantu belia di Malaysia mewarisi seni tradisional. Huraikan juga usaha lain untuk mencapai tujuan tersebut.',
    EssayPattern.given,
    [
      'Punca minat belia merosot',
      'Faedah pelancongan',
      'Peranan bengkel seni',
      'Usaha lain untuk mewariskan seni',
    ],
    {2, 3},
    'Ayat pertama menamakan bengkel untuk dihuraikan. Ayat kedua membuka ruang kepada usaha lain yang melibatkan belia.',
    ['Bengkel seni', 'Usaha lain'],
    'Satu isi tentang bengkel bersama penggiat seni dan empat isi tentang usaha lain.',
    [
      idea(
        'Mewujudkan kelab seni tradisional di sekolah untuk latihan berkala.',
        1,
        'kelab',
      ),
      idea(
        'Melalui bengkel, belia boleh meniru teknik penggiat seni dan menerima teguran secara langsung.',
        0,
        'bengkel',
      ),
      distractor(
        'Pertunjukan kebudayaan boleh menambah pendapatan hotel.',
        'Isi ini membincangkan manfaat ekonomi kepada hotel.',
      ),
      idea(
        'Merakam panduan teknik tradisional untuk rujukan kendiri belia.',
        1,
        'rakaman',
      ),
      idea(
        'Menyediakan pentas komuniti untuk belia mempersembahkan hasil latihan.',
        1,
        'pentas',
      ),
      idea(
        'Meminjamkan alat muzik tradisional kepada belia yang tidak mampu membelinya.',
        1,
        'alat',
      ),
      idea(
        'Menawarkan biasiswa latihan seni tradisional kepada belia berbakat.',
        1,
        'biasiswa',
      ),
    ],
    requiredConcept: 'bengkel',
  ),
  EssayPilot(
    's1-perpaduan',
    'Pergaulan antara kaum',
    'Huraikan halangan kepada pergaulan antara kaum dalam kalangan belia di Malaysia dan usaha pertubuhan belia untuk mengatasinya.',
    EssayPattern.split,
    [
      'Halangan pergaulan',
      'Usaha pertubuhan belia',
      'Manfaat perpaduan',
      'Tugas kerajaan negeri',
    ],
    {0, 1},
    'Kehendak pertama ialah halangan pergaulan. Kehendak kedua menentukan pertubuhan belia sebagai pihak yang perlu bertindak.',
    ['Halangan', 'Usaha pertubuhan belia'],
    'Pilih dua halangan dan tiga usaha, atau tiga halangan dan dua usaha.',
    [
      idea(
        'Prasangka menyebabkan belia mengelak daripada berkenalan dengan kaum lain.',
        0,
        'prasangka',
      ),
      idea(
        'Membentuk pasukan sukan yang mencampurkan peserta pelbagai kaum.',
        1,
        'sukan',
      ),
      idea(
        'Pengasingan lingkungan pergaulan mengehadkan peluang untuk bertemu.',
        0,
        'lingkungan',
      ),
      distractor(
        'Perpaduan yang kukuh menjadikan komuniti lebih aman.',
        'Ini manfaat perpaduan.',
      ),
      idea(
        'Mengadakan dialog untuk membincangkan salah faham tentang adat.',
        1,
        'dialog',
      ),
      idea(
        'Kesukaran menggunakan bahasa yang difahami bersama membantutkan perbualan.',
        0,
        'bahasa',
      ),
      idea(
        'Memadankan sukarelawan berlainan kaum untuk membimbing seorang rakan baharu.',
        1,
        'rakan',
      ),
    ],
  ),
];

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
