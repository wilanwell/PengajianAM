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

  /// The server row's `content` payload. `id` lives on the row itself.
  Map<String, Object?> toJson() => {
    'schemaVersion': 1,
    'title': title,
    'prompt': prompt,
    'pattern': pattern.name,
    'focusChoices': focusChoices,
    'correctFocus': correctFocus.toList()..sort(),
    'focusReason': focusReason,
    'groups': groups,
    'patternReason': patternReason,
    'cards': [
      for (final card in cards)
        card.reason == null
            ? {'text': card.text, 'group': card.group, 'concept': card.concept}
            : {'text': card.text, 'reason': card.reason},
    ],
    'requiredConcept': ?requiredConcept,
    'ideaCount': ideaCount,
  };

  /// Builds an essay from server content and refuses anything the practice
  /// flow cannot grade: an unknown pattern, out-of-range indexes, a missing
  /// required idea or an outline that cannot be completed.
  factory EssayPilot.fromJson(String id, Map<String, dynamic> json) {
    Never invalid(String why) =>
        throw FormatException('Esei $id tidak sah: $why.');
    String text(Object? value, String field) =>
        value is String && value.trim().isNotEmpty ? value : invalid(field);
    List<String> texts(Object? value, String field) => value is List
        ? [for (final item in value) text(item, field)]
        : invalid(field);
    if (id.trim().isEmpty || json['schemaVersion'] != 1) invalid('versi');
    final pattern = EssayPattern.values.firstWhere(
      (p) => p.name == json['pattern'],
      orElse: () => invalid('pola'),
    );
    final focusChoices = texts(json['focusChoices'], 'fokus');
    final groups = texts(json['groups'], 'kumpulan');
    final rawFocus = json['correctFocus'];
    final correctFocus = rawFocus is List
        ? {
            for (final i in rawFocus)
              i is int && i >= 0 && i < focusChoices.length
                  ? i
                  : invalid('fokus betul'),
          }
        : invalid('fokus betul');
    final ideaCount = json['ideaCount'] ?? 5;
    final rawCards = json['cards'];
    if (rawCards is! List) invalid('kad');
    final cards = <Idea>[
      for (final raw in rawCards)
        if (raw is! Map)
          invalid('kad')
        else if (raw['reason'] != null)
          distractor(text(raw['text'], 'kad'), text(raw['reason'], 'sebab'))
        else
          idea(
            text(raw['text'], 'kad'),
            raw['group'] is int &&
                    (raw['group'] as int) >= 0 &&
                    (raw['group'] as int) < groups.length
                ? raw['group'] as int
                : invalid('kumpulan kad'),
            text(raw['concept'], 'konsep'),
          ),
    ];
    final requiredConcept = json['requiredConcept'];
    if (focusChoices.length != 4 ||
        focusChoices.toSet().length != 4 ||
        correctFocus.isEmpty ||
        groups.length != (pattern == EssayPattern.single ? 1 : 2) ||
        (ideaCount != 4 && ideaCount != 5) ||
        (pattern == EssayPattern.given) != (requiredConcept is String) ||
        (requiredConcept is String &&
            !cards.any((c) => c.group == 0 && c.concept == requiredConcept))) {
      invalid('struktur');
    }
    final essay = EssayPilot(
      id,
      text(json['title'], 'tajuk'),
      text(json['prompt'], 'soalan'),
      pattern,
      List.unmodifiable(focusChoices),
      Set.unmodifiable(correctFocus),
      text(json['focusReason'], 'sebab fokus'),
      List.unmodifiable(groups),
      text(json['patternReason'], 'sebab agihan'),
      List.unmodifiable(cards),
      requiredConcept: requiredConcept as String?,
      ideaCount: ideaCount as int,
    );
    final example = essay.exampleOutline();
    if (example.length != ideaCount || essay.checkOutline(example) != null) {
      invalid('rangka contoh');
    }
    return essay;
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

final essayPilots = <EssayPilot>[
  EssayPilot(
    's2-undangundang',
    'Kedaulatan Undang-Undang',
    'Prinsip Kedaulatan Undang-Undang dalam Rukun Negara menjamin keadilan kepada semua rakyat. Huraikan peranan rakyat Malaysia dalam menghayati prinsip tersebut.',
    EssayPattern.single,
    [
      'Peranan kerajaan',
      'Peranan rakyat',
      'Kepentingan prinsip kepada negara',
      'Punca prinsip kurang dihayati',
    ],
    {1},
    'Frasa “peranan rakyat Malaysia” menetapkan pihak yang bertindak dan fokus tunggal.',
    ['Peranan rakyat'],
    'Kelima-lima isi perlu menerangkan peranan rakyat yang berbeza.',
    [
      idea('Mematuhi peraturan jalan raya ketika memandu.', 0, 'jalan'),
      distractor(
        'Polis menguatkuasakan undang-undang dan menangkap penjenayah.',
        'Pelakunya ialah polis, bukan rakyat.',
      ),
      idea('Melaporkan kegiatan jenayah kepada pihak berkuasa.', 0, 'lapor'),
      idea(
        'Menyelesaikan pertikaian melalui saluran undang-undang.',
        0,
        'saluran',
      ),
      idea('Tidak memandu melebihi had laju yang ditetapkan.', 0, 'jalan'),
      idea('Membayar cukai dan saman mengikut tempoh.', 0, 'cukai'),
      distractor(
        'Negara menjadi aman dan pelabur berasa yakin.',
        'Ini kepentingan prinsip, bukan peranan rakyat.',
      ),
      idea('Menghormati keputusan mahkamah.', 0, 'mahkamah'),
      idea(
        'Tidak menyebarkan kandungan yang melanggar undang-undang di media sosial.',
        0,
        'media',
      ),
    ],
  ),
  EssayPilot(
    's2-karbon',
    'Mengurangkan pelepasan karbon',
    'Penggunaan pengangkutan awam merupakan salah satu langkah mengurangkan pelepasan karbon di Malaysia. Selain penggunaan pengangkutan awam, jelaskan langkah lain untuk mengurangkan pelepasan karbon demi pembangunan lestari.',
    EssayPattern.given,
    [
      'Punca pelepasan karbon',
      'Pengangkutan awam sebagai isi yang diberi',
      'Langkah lain mengurangkan karbon',
      'Kesan pemanasan global',
    ],
    {1, 2},
    'Soalan menyebut satu langkah, iaitu penggunaan pengangkutan awam, dan meminta langkah lain untuk tujuan yang sama.',
    ['Langkah yang diberi', 'Langkah lain'],
    'Satu isi mesti menghuraikan penggunaan pengangkutan awam. Empat isi lain perlu mengemukakan langkah yang berbeza.',
    [
      idea('Memasang panel solar di bumbung rumah dan bangunan.', 1, 'solar'),
      idea(
        'Menggalakkan rakyat menaiki MRT, LRT dan bas untuk mengurangkan kenderaan persendirian.',
        0,
        'awam',
      ),
      distractor(
        'Kilang membakar bahan api fosil untuk menjana tenaga.',
        'Ini punca pelepasan karbon.',
      ),
      idea(
        'Memberikan insentif kepada pembeli kenderaan elektrik.',
        1,
        'elektrik',
      ),
      idea('Menanam pokok untuk menyerap karbon dioksida.', 1, 'pokok'),
      idea('Membina bangunan hijau yang cekap tenaga.', 1, 'bangunan'),
      distractor(
        'Suhu purata dunia terus meningkat.',
        'Ini kesan pemanasan global.',
      ),
      idea(
        'Mengitar semula sisa untuk mengurangkan pembakaran sampah.',
        1,
        'kitar',
      ),
    ],
    requiredConcept: 'awam',
  ),
  EssayPilot(
    's2-obesiti',
    'Masalah obesiti',
    'Kadar obesiti dalam kalangan rakyat Malaysia semakin membimbangkan. Bincangkan punca masalah obesiti dan langkah untuk mengatasinya.',
    EssayPattern.split,
    [
      'Punca obesiti',
      'Kesan obesiti',
      'Langkah mengatasi obesiti',
      'Rawatan di hospital',
    ],
    {0, 2},
    'Soalan meminta “punca masalah obesiti” dan “langkah untuk mengatasinya”. Kesan tidak diminta.',
    ['Punca', 'Langkah'],
    'Soalan meminta dua fokus. Rangka latihan ini menerima dua punca dan tiga langkah atau tiga punca dan dua langkah.',
    [
      idea(
        'Gaya hidup kurang aktif kerana banyak masa dihabiskan dengan gajet.',
        0,
        'aktif',
      ),
      idea(
        'Menjalankan kempen pemakanan sihat secara berterusan.',
        1,
        'kempen',
      ),
      distractor(
        'Risiko penyakit kencing manis dan jantung meningkat.',
        'Ini kesan obesiti.',
      ),
      idea(
        'Pengambilan makanan dan minuman tinggi gula serta lemak.',
        0,
        'gula',
      ),
      idea('Mengenakan cukai ke atas minuman bergula.', 1, 'cukai'),
      idea(
        'Waktu kerja yang panjang menyebabkan orang ramai bergantung kepada makanan segera.',
        0,
        'segera',
      ),
      distractor(
        'Hospital menambah bilangan katil wad.',
        'Ini tindakan rawatan, bukan langkah mengatasi punca obesiti.',
      ),
      idea(
        'Menyediakan lebih banyak kemudahan riadah di kawasan perumahan.',
        1,
        'riadah',
      ),
    ],
  ),
];
