part 'essay_semesters.dart';
part 'essay_bank_s1.dart';
part 'essay_bank_s2.dart';
part 'essay_bank_s3.dart';

enum EssayPattern {
  single,
  given,
  split;

  String labelFor(int count) => switch (this) {
    single => '$count+0',
    given => '1+${count - 1}',
    split => count == 4 ? '2+2' : '2+3 atau 3+2',
  };
}

// Group indexes refer to the essay's displayed focus labels. A null group
// marks a distractor. Equivalent cards share a concept.
typedef Idea = ({String text, int? group, String concept, String? reason});
Idea idea(String text, int group, String concept) =>
    (text: text, group: group, concept: concept, reason: null);
Idea distractor(String text, String reason) =>
    (text: text, group: null, concept: '', reason: reason);

class EssayPilot {
  const EssayPilot(
    this.id,
    this.title,
    this.prompt,
    this.pattern,
    this.focusChoices,
    this.correctFocus,
    this.focusReason,
    this.groups,
    this.patternReason,
    this.cards, {
    this.requiredConcept,
    this.ideaCount = 5,
  });
  final String id, title, prompt, focusReason, patternReason;
  final EssayPattern pattern;
  final List<String> focusChoices, groups;
  final Set<int> correctFocus;
  final List<Idea> cards;
  final String? requiredConcept;
  final int ideaCount;
  String get ideaWord => ideaCount == 4 ? 'empat' : 'lima';

  String? checkOutline(Map<int, int> placements) {
    final issues = <String>[];
    final firstCardByConcept = <String, String>{};
    final counts = List.filled(groups.length, 0);
    for (final (index, card) in cards.indexed) {
      final group = placements[index];
      if (group == null) continue;
      counts[group]++;
      if (card.reason != null) {
        issues.add('“${card.text}” — ${card.reason}');
        continue;
      }
      if (card.group != group) {
        issues.add('“${card.text}” sesuai di bawah “${groups[card.group!]}”.');
      }
      final first = firstCardByConcept[card.concept];
      if (first == null) {
        firstCardByConcept[card.concept] = card.text;
      } else {
        issues.add(
          '“${card.text}” mengulangi idea “$first”. Pilih salah satu sahaja.',
        );
      }
    }
    if (requiredConcept != null &&
        !firstCardByConcept.containsKey(requiredConcept)) {
      issues.add('Sertakan idea yang dinamakan dalam soalan. $patternReason');
    }
    if (placements.length != ideaCount) {
      issues.add(
        'Anda memilih ${placements.length} kad. Rangka memerlukan $ideaWord isi berlainan.',
      );
    }
    if (pattern == EssayPattern.split &&
        (counts.any((n) => n > ideaCount - 2) ||
            (placements.length == ideaCount && counts.any((n) => n < 2)))) {
      issues.add(
        'Agihan pilihan anda ialah ${counts.join('+')}. $patternReason',
      );
    }
    return issues.isEmpty
        ? null
        : issues.map((message) => '• $message').join('\n');
  }

  Map<int, int> exampleOutline() {
    final quota = switch (pattern) {
      EssayPattern.single => [ideaCount],
      EssayPattern.given => [1, ideaCount - 1],
      EssayPattern.split => [2, ideaCount - 2],
    };
    final example = <int, int>{};
    final concepts = <String>{};
    for (final (index, card) in cards.indexed) {
      final group = card.group;
      if (group == null || quota[group] == 0 || !concepts.add(card.concept)) {
        continue;
      }
      example[index] = group;
      quota[group]--;
    }
    return example;
  }
}

final essayPilots = [
  EssayPilot(
    'kejiranan',
    'Kejiranan di bandar',
    'Huraikan langkah yang boleh diambil oleh penduduk untuk mengukuhkan semangat kejiranan di kawasan perumahan bandar.',
    EssayPattern.single,
    [
      'Langkah pihak berkuasa tempatan',
      'Langkah penduduk',
      'Kesan terhadap keselamatan',
      'Punca hubungan renggang',
    ],
    {1},
    'Frasa “langkah yang boleh diambil oleh penduduk” menetapkan tindakan dan pihak yang perlu bertindak.',
    ['Langkah penduduk'],
    'Kelima-lima isi perlu menerangkan tindakan penduduk.',
    [
      idea('Mengadakan gotong-royong bersama jiran.', 0, 'gotong'),
      distractor(
        'Penduduk lebih berasa selamat.',
        'Ini kesan kepada penduduk.',
      ),
      idea('Menziarahi jiran yang sakit atau ditimpa musibah.', 0, 'ziarah'),
      idea('Membentuk rondaan sukarela kejiranan.', 0, 'rondaan'),
      idea(
        'Membersihkan taman bersama-sama melalui gotong-royong.',
        0,
        'gotong',
      ),
      idea('Mewujudkan saluran komunikasi sesama jiran.', 0, 'komunikasi'),
      distractor(
        'Majlis bandaraya menyediakan dewan komuniti.',
        'Pelakunya ialah majlis bandaraya.',
      ),
      idea(
        'Menganjurkan rumah terbuka bersama jiran pelbagai kaum.',
        0,
        'rumah-terbuka',
      ),
      idea('Menubuhkan kumpulan bantuan kecemasan sesama jiran.', 0, 'bantuan'),
    ],
  ),
  EssayPilot(
    'air',
    'Penggunaan air di rumah',
    'Huraikan bagaimana membaiki paip yang bocor dapat mengurangkan pembaziran air di rumah. Huraikan juga langkah lain yang boleh diambil oleh isi rumah untuk tujuan yang sama.',
    EssayPattern.given,
    [
      'Punca kerosakan paip',
      'Pembaikan paip bocor sebagai langkah yang diberi',
      'Langkah lain oleh isi rumah',
      'Kesan gangguan air',
    ],
    {1, 2},
    'Ayat pertama meminta anda menghuraikan pembaikan paip. Ayat kedua meminta tindakan lain oleh pihak yang sama.',
    ['Langkah yang diberi', 'Langkah lain'],
    'Satu isi mesti menghuraikan pembaikan paip bocor. Empat isi lain perlu mengemukakan langkah berbeza.',
    [
      idea('Menggunakan air hujan untuk menyiram tanaman.', 1, 'hujan'),
      idea(
        'Membaiki paip bocor supaya air tidak terus mengalir keluar.',
        0,
        'baiki',
      ),
      distractor(
        'Syarikat air menggantikan paip utama di jalan raya.',
        'Langkah ini di bawah tanggungjawab syarikat air.',
      ),
      idea('Menutup pili ketika memberus gigi.', 1, 'pili'),
      idea('Membasuh pakaian apabila muatan mesin mencukupi.', 1, 'muatan'),
      idea('Menggunakan baldi untuk mencuci kenderaan.', 1, 'baldi'),
      distractor(
        'Tekanan air yang tinggi boleh merosakkan sambungan paip.',
        'Ini menerangkan punca kerosakan.',
      ),
      idea('Memasang alat penghad aliran pada pancuran mandi.', 1, 'aliran'),
    ],
    requiredConcept: 'baiki',
  ),
  EssayPilot(
    'kantin',
    'Pembaziran makanan di kantin',
    'Huraikan punca pembaziran makanan di kantin sekolah dan langkah yang boleh diambil oleh pengusaha kantin untuk mengurangkannya.',
    EssayPattern.split,
    [
      'Punca pembaziran makanan',
      'Kesan terhadap murid',
      'Langkah pengusaha kantin',
      'Tindakan penguatkuasaan kementerian',
    ],
    {0, 2},
    'Soalan meminta “punca pembaziran” dan “langkah ... oleh pengusaha kantin”. Perhatikan siapa yang perlu bertindak.',
    ['Punca', 'Langkah pengusaha'],
    'Soalan meminta dua fokus. Rangka latihan ini menerima dua punca dan tiga langkah atau tiga punca dan dua langkah.',
    [
      idea(
        'Murid membeli lebih banyak makanan daripada yang diperlukan.',
        0,
        'beli',
      ),
      idea('Menawarkan pilihan saiz hidangan.', 1, 'saiz-pilihan'),
      distractor(
        'Kos pelupusan sisa makanan meningkat.',
        'Ini kesan pembaziran.',
      ),
      idea(
        'Saiz hidangan tetap terlalu besar bagi sesetengah murid.',
        0,
        'saiz-tetap',
      ),
      idea(
        'Menggunakan prapesanan untuk menganggar permintaan.',
        1,
        'prapesan',
      ),
      idea(
        'Pengusaha memasak berlebihan akibat anggaran kehadiran yang tersasar.',
        0,
        'lebihan',
      ),
      distractor(
        'Kementerian menggubal peraturan pengurusan sisa.',
        'Kehendak kedua menetapkan tindakan pengusaha kantin.',
      ),
      idea(
        'Memasak secara berperingkat mengikut jualan semasa.',
        1,
        'peringkat',
      ),
    ],
  ),
];
