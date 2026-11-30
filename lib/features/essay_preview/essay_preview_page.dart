import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_radius.dart';
import '../../app/theme/app_spacing.dart';
import '../../core/errors/error_reporter.dart';
import 'essay_pilots.dart';
import 'essay_practice_widgets.dart';
import 'essay_storage.dart';

List<String> _stepLabels(EssayPilot essay) => [
  'Kenal pasti kehendak',
  'Pilih agihan ${essay.ideaWord} isi',
  'Bina rangka isi',
];
const _success = 'Tepat pada cubaan pertama';
const _assisted = 'Tepat selepas petunjuk';
const _shown = 'Pembetulan diberikan';

class EssayPracticePage extends StatefulWidget {
  const EssayPracticePage({
    super.key,
    required this.owner,
    this.semester = 2,
    this.essays,
  });
  final String owner;
  final int semester;

  /// Essays from the server bank; the bundled essays when null.
  final List<EssayPilot>? essays;

  @override
  State<EssayPracticePage> createState() => _EssayPracticePageState();
}

class _EssayPracticePageState extends State<EssayPracticePage> {
  late Future<Map<String, int>> progress = _readProgress();
  List<EssayPilot> get essays =>
      widget.essays ?? essaysForSemester(widget.semester);

  Future<Map<String, int>> _readProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final steps = <String, int>{};
    for (final essay in essays) {
      final raw = prefs.getString(essayStorageKey(widget.owner, essay.id));
      if (raw != null) {
        steps[essay.id] = (jsonDecode(raw) as Map)['step'] as int;
      }
    }
    return steps;
  }

  Future<void> _open(EssayPilot essay, List<EssayPilot> remaining) async {
    final queue = [essay, ...remaining.where((item) => item.id != essay.id)];
    var index = 0;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StatefulBuilder(
          builder: (context, updateSession) => _EssaySession(
            key: ValueKey(queue[index].id),
            essay: queue[index],
            owner: widget.owner,
            onNext: index + 1 < queue.length
                ? () => updateSession(() {
                    index++;
                  })
                : null,
          ),
        ),
      ),
    );
    if (mounted) _refreshProgress();
  }

  void _refreshProgress() {
    final next = _readProgress();
    setState(() {
      progress = next;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Latihan Bahagian C')),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: AppSpacing.screenPadding,
            children: [
              EssayIntroCard(semester: widget.semester),
              const SizedBox(height: AppSpacing.md),
              FutureBuilder<Map<String, int>>(
                future: progress,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return EssaySurface(
                      child: Padding(
                        padding: AppSpacing.cardPadding,
                        child: Column(
                          children: [
                            const EssayIconNote(
                              icon: Icons.info_outline_rounded,
                              text: 'Kemajuan gagal dimuatkan. Cuba lagi.',
                            ),
                            const SizedBox(height: AppSpacing.md),
                            OutlinedButton(
                              onPressed: _refreshProgress,
                              child: const Text('Cuba lagi'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Padding(
                      padding: AppSpacing.largeCardPadding,
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final states = snapshot.requireData;
                  final remaining = [
                    ...essays.where((essay) => (states[essay.id] ?? 3) < 3),
                    ...essays.where((essay) => !states.containsKey(essay.id)),
                  ];
                  final next = remaining.firstOrNull;
                  final completed = essays.where(
                    (essay) => states[essay.id] == 3,
                  );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      EssayProgressCard(
                        completed: completed.length,
                        total: essays.length,
                        nextTitle: next?.title,
                        onStart: next == null
                            ? null
                            : () => _open(next, remaining),
                        actionLabel: next != null && states.containsKey(next.id)
                            ? 'Sambung latihan'
                            : completed.isEmpty
                            ? 'Mula latihan'
                            : 'Mulakan esei seterusnya',
                      ),
                      const SizedBox(height: AppSpacing.md),
                      EssayGuideCard(ideaWord: essays.first.ideaWord),
                      if (completed.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'Latihan selesai',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        for (final essay in completed)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.sm,
                            ),
                            child: EssaySurface(
                              child: ListTile(
                                contentPadding: AppSpacing.cardPadding,
                                leading: const Icon(
                                  Icons.check_circle_outline_rounded,
                                  color: AppColors.success,
                                ),
                                title: Text(essay.title),
                                subtitle: const Text('Semak rangka latihan'),
                                trailing: const Icon(
                                  Icons.chevron_right_rounded,
                                ),
                                onTap: () => _open(essay, remaining),
                              ),
                            ),
                          ),
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _EssaySession extends StatefulWidget {
  const _EssaySession({
    super.key,
    required this.essay,
    required this.owner,
    required this.onNext,
  });
  final EssayPilot essay;
  final String owner;
  final VoidCallback? onNext;
  @override
  State<_EssaySession> createState() => _EssaySessionState();
}

class _EssaySessionState extends State<_EssaySession> {
  EssayPilot get essay => widget.essay;
  String get storageKey => essayStorageKey(widget.owner, essay.id);
  final _scroll = ScrollController();
  final _feedbackKey = GlobalKey();
  late SharedPreferences prefs;
  bool ready = false;
  String? loadError;
  int step = 0;
  Set<int> focus = {};
  int? pattern;
  Map<int, int> placements = {};
  List<int> attempts = [0, 0, 0];
  List<String?> results = [null, null, null];
  String feedback = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw != null) {
        final data = jsonDecode(raw) as Map;
        step = data['step'] as int;
        focus = Set<int>.from(data['focus'] as List);
        pattern = data['pattern'] as int?;
        placements = {
          for (final pair in data['placements'] as List)
            pair[0] as int: pair[1] as int,
        };
        attempts = List<int>.from(data['attempts'] as List);
        results = List<String?>.from(data['results'] as List);
        feedback = data['feedback'] as String;
      }
      if (mounted) setState(() => ready = true);
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      if (mounted) {
        setState(() => loadError = 'Sesi setempat tidak dapat dibaca.');
      }
    }
  }

  Future<void> _change(VoidCallback action) async {
    setState(action);
    try {
      final saved = await prefs.setString(
        storageKey,
        jsonEncode({
          'step': step,
          'focus': focus.toList(),
          'pattern': pattern,
          'placements': [
            for (final e in placements.entries) [e.key, e.value],
          ],
          'attempts': attempts,
          'results': results,
          'feedback': feedback,
        }),
      );
      if (!saved) throw StateError('save');
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kemajuan pada peranti ini gagal disimpan.'),
          ),
        );
      }
    }
  }

  void _editAnswer(VoidCallback edit) {
    _change(() {
      edit();
      feedback = '';
    });
  }

  void _check() {
    final String? mistake = switch (step) {
      0 =>
        focus.length == essay.correctFocus.length &&
                focus.containsAll(essay.correctFocus)
            ? null
            : 'Semak kata tugas, isu dan pihak yang disebut dalam soalan.',
      1 =>
        pattern == essay.pattern.index
            ? null
            : 'Semak sama ada soalan memberi satu idea wajib atau meminta dua fokus berbeza.',
      _ => essay.checkOutline(placements),
    };
    _change(() {
      attempts[step]++;
      if (mistake == null || attempts[step] >= 2) {
        results[step] = mistake != null
            ? _shown
            : attempts[step] == 1
            ? _success
            : _assisted;
        feedback = switch (step) {
          0 =>
            '${essay.correctFocus.map((i) => essay.focusChoices[i]).join(' dan ')}. ${essay.focusReason}',
          1 =>
            '${essay.pattern.labelFor(essay.ideaCount)}. ${essay.patternReason}',
          _ =>
            mistake == null
                ? 'Semua isi anda memenuhi kehendak dan agihan soalan.'
                : '$mistake\nLihat contoh rangka di bawah.',
        };
      } else {
        feedback = step == 2
            ? '$mistake\nUbah pilihan dan semak sekali lagi.'
            : '$mistake Ubah pilihan dan semak sekali lagi.';
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final panel = _feedbackKey.currentContext;
      if (panel != null) {
        Scrollable.ensureVisible(
          panel,
          alignmentPolicy: step == 2
              ? ScrollPositionAlignmentPolicy.explicit
              : ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
    });
  }

  void _advance() {
    _change(() {
      step++;
      feedback = '';
    });
    _scroll.jumpTo(0);
  }

  List<Widget> _outline(Map<int, int> outline) => [
    for (final (index, group) in essay.groups.indexed)
      Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: EssaySurface(
          child: Padding(
            padding: AppSpacing.cardPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  group,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(color: AppColors.primary),
                ),
                const SizedBox(height: AppSpacing.xs),
                for (final item in outline.entries.where(
                  (e) => e.value == index,
                ))
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 5),
                          child: Icon(
                            Icons.circle,
                            size: 6,
                            color: AppColors.accentGold,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: Text(essay.cards[item.key].text)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
  ];

  Widget _questionPanel(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: AppColors.surface,
      border: Border(bottom: BorderSide(color: AppColors.border)),
    ),
    child: SingleChildScrollView(
      padding: AppSpacing.screenPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'SOALAN ESEI',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppColors.primary,
              letterSpacing: .7,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(essay.prompt, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    ),
  );

  Widget _taskHeading(bool locked) {
    final text = Theme.of(context).textTheme;
    final instruction = switch (step) {
      0 => 'Tandakan semua kehendak yang diminta.',
      1 => 'Pilih satu agihan yang sesuai.',
      _ =>
        'Letakkan ${essay.ideaWord} isi dalam kumpulan yang sesuai. Biarkan kad lain kosong.',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_stepLabels(essay)[step], style: text.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          instruction,
          style: text.bodyMedium?.copyWith(color: AppColors.secondaryText),
        ),
        const SizedBox(height: AppSpacing.sm),
        // The outline selection count lives in the fixed bottom bar so it
        // stays visible while the learner scrolls through the cards.
        _TaskBadge(
          icon: locked ? Icons.lock_outline_rounded : Icons.replay_rounded,
          label: locked
              ? '${attempts[step]} percubaan digunakan'
              : 'Percubaan ${attempts[step] + 1} / 2',
        ),
        const SizedBox(height: AppSpacing.md),
      ],
    );
  }

  List<Widget> _answerChoices(bool locked) {
    if (step == 0) {
      return [
        for (final (i, label) in essay.focusChoices.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: EssaySurface(
              selected: focus.contains(i),
              child: CheckboxListTile(
                value: focus.contains(i),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                activeColor: AppColors.actionBlue,
                title: Text(
                  label,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                onChanged: locked
                    ? null
                    : (checked) => _editAnswer(() {
                        if (checked == true) {
                          focus.add(i);
                        } else {
                          focus.remove(i);
                        }
                      }),
              ),
            ),
          ),
      ];
    }
    if (step == 1) {
      return [
        for (final p in EssayPattern.values)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: EssaySurface(
              selected: pattern == p.index,
              child: Semantics(
                checked: pattern == p.index,
                inMutuallyExclusiveGroup: true,
                child: ListTile(
                  contentPadding: AppSpacing.cardPadding,
                  title: Text(
                    p.labelFor(essay.ideaCount),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  leading: Icon(
                    pattern == p.index
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: pattern == p.index
                        ? AppColors.actionBlue
                        : AppColors.secondaryText,
                  ),
                  enabled: !locked,
                  onTap: () => _editAnswer(() => pattern = p.index),
                ),
              ),
            ),
          ),
      ];
    }
    return [
      for (final (i, card) in essay.cards.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: EssaySurface(
            selected: placements.containsKey(i),
            child: Padding(
              padding: AppSpacing.cardPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'ISI ${i + 1}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.secondaryText,
                      letterSpacing: .5,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(card.text, style: Theme.of(context).textTheme.bodyLarge),
                  const SizedBox(height: AppSpacing.sm),
                  LayoutBuilder(
                    builder: (context, constraints) => Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xxs,
                      children: [
                        for (final (group, label) in essay.groups.indexed)
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: constraints.maxWidth,
                            ),
                            child: FilterChip(
                              label: Text(label),
                              selectedColor: AppColors.softBlue,
                              checkmarkColor: AppColors.actionBlue,
                              selected: placements[i] == group,
                              onSelected: locked
                                  ? null
                                  : (selected) => _editAnswer(() {
                                      if (selected) {
                                        placements[i] = group;
                                      } else {
                                        placements.remove(i);
                                      }
                                    }),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ];
  }

  List<Widget> _resultSummary() => [
    const Icon(Icons.task_alt_rounded, size: 44, color: AppColors.primary),
    const SizedBox(height: AppSpacing.sm),
    Text('Hasil latihan', style: Theme.of(context).textTheme.headlineSmall),
    const SizedBox(height: AppSpacing.xs),
    const Text('Semak langkah dan rangka isi sebelum meneruskan latihan.'),
    const SizedBox(height: AppSpacing.lg),
    EssaySurface(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Column(
          children: [
            for (final (i, label) in _stepLabels(essay).indexed) ...[
              if (i > 0) const Divider(height: AppSpacing.lg),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    results[i] == _shown
                        ? Icons.lightbulb_outline_rounded
                        : Icons.check_circle_outline_rounded,
                    color: results[i] == _shown
                        ? AppColors.primary
                        : AppColors.success,
                    size: 22,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          results[i]!,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.secondaryText),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    ),
    const SizedBox(height: AppSpacing.lg),
    Text(
      results[2] == _shown
          ? 'Contoh rangka selepas pembetulan'
          : 'Rangka ${essay.ideaWord} isi anda',
      style: Theme.of(context).textTheme.titleLarge,
    ),
    ..._outline(results[2] == _shown ? essay.exampleOutline() : placements),
    const SizedBox(height: AppSpacing.lg),
    if (widget.onNext != null)
      FilledButton.icon(
        onPressed: widget.onNext,
        label: const Text('Esei seterusnya'),
        icon: const Icon(Icons.arrow_forward_rounded),
      )
    else
      const EssayIconNote(
        icon: Icons.check_circle_outline_rounded,
        text: 'Anda telah menyelesaikan semua esei Bahagian C.',
      ),
    const SizedBox(height: AppSpacing.sm),
    OutlinedButton(
      onPressed: () => Navigator.of(context).pop(),
      child: const Text('Kembali ke latihan'),
    ),
    const SizedBox(height: AppSpacing.xs),
    TextButton.icon(
      onPressed: () {
        _change(() {
          step = 0;
          focus = {};
          pattern = null;
          placements = {};
          attempts = [0, 0, 0];
          results = [null, null, null];
          feedback = '';
        });
        _scroll.jumpTo(0);
      },
      icon: const Icon(Icons.replay_rounded),
      label: const Text('Cuba semula'),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final done = step == 3;
    final locked = done || results[step] != null;
    final hasAnswer = switch (step) {
      0 => focus.isNotEmpty,
      1 => pattern != null,
      _ => placements.isNotEmpty,
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(essay.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      bottomNavigationBar: !ready || done
          ? null
          : DecoratedBox(
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: SafeArea(
                top: false,
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Padding(
                      padding: AppSpacing.screenPadding,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (step == 2 && !locked) ...[
                            _OutlineSelectionSummary(
                              selected: placements.length,
                              required: essay.ideaCount,
                              groupCounts: [
                                for (final (index, group)
                                    in essay.groups.indexed)
                                  (
                                    group,
                                    placements.values
                                        .where((g) => g == index)
                                        .length,
                                  ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                          ],
                          FilledButton(
                            onPressed: locked
                                ? _advance
                                : hasAnswer
                                ? _check
                                : null,
                            child: Text(
                              locked
                                  ? step == 2
                                        ? 'Lihat rangka'
                                        : 'Langkah seterusnya'
                                  : 'Semak',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
      body: SafeArea(
        bottom: done,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: !ready
                ? Center(
                    child: loadError == null
                        ? const CircularProgressIndicator()
                        : Padding(
                            padding: AppSpacing.cardPadding,
                            child: Text(loadError!),
                          ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: AppSpacing.screenPadding,
                        child: EssayStepProgress(step: step),
                      ),
                      Flexible(
                        flex: 0,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: MediaQuery.sizeOf(context).height * .26,
                          ),
                          child: _questionPanel(context),
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          controller: _scroll,
                          padding: AppSpacing.screenPadding,
                          children: [
                            // Build the short task as a unit so feedback can
                            // always be scrolled into view from the fixed CTA.
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (!done) ...[
                                  _taskHeading(locked),
                                  ..._answerChoices(locked),
                                  if (feedback.isNotEmpty)
                                    _AnswerFeedback(
                                      key: _feedbackKey,
                                      correct:
                                          results[step] == _success ||
                                          results[step] == _assisted,
                                      explanation: feedback,
                                    ),
                                  if (step == 2 && results[2] == _shown)
                                    ..._outline(essay.exampleOutline()),
                                  const SizedBox(height: AppSpacing.md),
                                ] else
                                  ..._resultSummary(),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Always-visible count of chosen outline cards, with what is still needed.
class _OutlineSelectionSummary extends StatelessWidget {
  const _OutlineSelectionSummary({
    required this.selected,
    required this.required,
    required this.groupCounts,
  });

  final int selected;
  final int required;
  final List<(String, int)> groupCounts;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (color, status) = selected == required
        ? (AppColors.success, 'Cukup. Tekan Semak.')
        : selected > required
        ? (AppColors.error, 'Lebih ${selected - required}. Buang pilihan.')
        : (AppColors.primary, 'Pilih ${required - selected} lagi');
    return Semantics(
      container: true,
      liveRegion: true,
      label: '$selected daripada $required isi dipilih. $status',
      child: ExcludeSemantics(
        child: Column(
          key: const Key('essay-outline-selection-summary'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Wrap so narrow screens and large text move the status below
            // the count instead of overflowing.
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xxs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      selected == required
                          ? Icons.check_circle_rounded
                          : Icons.checklist_rounded,
                      size: 20,
                      color: color,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        '$selected / $required isi dipilih',
                        style: text.titleSmall?.copyWith(color: color),
                      ),
                    ),
                  ],
                ),
                Text(status, style: text.bodySmall?.copyWith(color: color)),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                for (var i = 0; i < required; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpacing.xxs),
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: 6,
                      decoration: BoxDecoration(
                        color: i < selected ? color : AppColors.border,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              [for (final (group, n) in groupCounts) '$group: $n'].join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall?.copyWith(color: AppColors.secondaryText),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskBadge extends StatelessWidget {
  const _TaskBadge({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.xs,
      vertical: AppSpacing.xxs,
    ),
    decoration: const BoxDecoration(
      color: AppColors.softBlue,
      borderRadius: AppRadius.small,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.primary),
        const SizedBox(width: AppSpacing.xxs),
        Flexible(
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: AppColors.primary),
          ),
        ),
      ],
    ),
  );
}

class _AnswerFeedback extends StatelessWidget {
  const _AnswerFeedback({
    required this.correct,
    required this.explanation,
    super.key,
  });
  final bool correct;
  final String explanation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: correct
              ? AppColors.successBackground
              : AppColors.errorBackground,
          borderRadius: AppRadius.large,
          border: Border.all(
            color: correct ? AppColors.success : AppColors.error,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  correct
                      ? Icons.check_circle_outline_rounded
                      : Icons.info_outline_rounded,
                  color: correct ? AppColors.success : AppColors.error,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    correct ? 'Betul' : 'Salah',
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: correct ? AppColors.success : AppColors.error,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              explanation,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.primaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
