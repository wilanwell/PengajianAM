import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../core/errors/error_reporter.dart';
import '../data/personal_practice_repository.dart';
import '../domain/personal_practice_models.dart';
import '../domain/personal_practice_planner.dart';
import 'personal_practice_providers.dart';
import 'personal_practice_surface.dart';

class PersonalPracticePage extends ConsumerWidget {
  const PersonalPracticePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(personalPracticeDashboardProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Latihan Peribadi',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: data.when(
          skipLoadingOnRefresh: false,
          skipLoadingOnReload: false,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stack) => Center(
            child: Padding(
              padding: AppSpacing.screenPadding,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.cloud_off_outlined,
                    size: 40,
                    color: AppColors.secondaryText,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const Text(
                    'Latihan peribadi belum dapat dimuatkan.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton(
                    onPressed: () =>
                        ref.invalidate(personalPracticeDashboardProvider),
                    child: const Text('Cuba Semula'),
                  ),
                ],
              ),
            ),
          ),
          data: (value) => _PracticeDashboardView(data: value),
        ),
      ),
    );
  }
}

class _PracticeDashboardView extends ConsumerStatefulWidget {
  const _PracticeDashboardView({required this.data});
  final PracticeDashboard data;
  @override
  ConsumerState<_PracticeDashboardView> createState() =>
      _PracticeDashboardViewState();
}

class _PracticeDashboardViewState
    extends ConsumerState<_PracticeDashboardView> {
  String? _concept;
  int _count = 5;
  bool _showAllHistory = false;
  bool _busy = false;
  Future<void> _discard(String id) async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Buang draf latihan?'),
        content: const Text(
          'Jawapan dalam draf ini akan dipadam. Rekod latihan yang sudah selesai dikekalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Simpan draf'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Buang draf'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _busy = true);
    try {
      await (await ref.read(
        personalPracticeRepositoryProvider.future,
      )).discardDraft(id);
      if (mounted) ref.invalidate(personalPracticeDashboardProvider);
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Draf belum dapat dibuang. Sila cuba semula.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open({
    PracticePlan? plan,
    String? sessionId,
    String failureMessage =
        'Latihan belum dapat dimulakan. Semak sesi tersimpan dan cuba semula.',
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final repo = await ref.read(personalPracticeRepositoryProvider.future);
      final id = sessionId ?? (await repo.start(plan!)).id;
      if (!mounted) return;
      await context.pushNamed(
        RouteNames.personalPracticeSession,
        pathParameters: {'sessionId': id},
      );
      if (mounted) ref.invalidate(personalPracticeDashboardProvider);
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(failureMessage)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final planner = PersonalPracticePlanner(data.catalog);
    // Offer only lengths the chosen (or recommended) concept can fill.
    final counts = planner.availableCounts(
      _concept ?? planner.recommendedConcept(data.evidence),
    );
    final count = counts.contains(_count) ? _count : counts.last;
    final plan = _concept == null && count == data.plan.questionIds.length
        ? data.plan
        : planner.plan(
            evidence: data.evidence,
            sessions: data.sessions,
            conceptId: _concept,
            count: count,
          );
    final concept = plan.concept;
    final history = data.completed;
    final progress = data.conceptProgress;
    final textTheme = Theme.of(context).textTheme;
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(personalPracticeDashboardProvider);
        await ref.read(personalPracticeDashboardProvider.future);
      },
      child: ListView(
        key: const Key('personal-practice-dashboard'),
        padding: AppSpacing.screenPadding,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Text('Alih Bentuk Komunikasi', style: textTheme.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Semester 2 · Latihan mengikut konsep',
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (!data.analysisAvailable) ...[
            const _Notice(
              'Rekod Buku Kesilapan belum dapat dimuatkan. Latihan asas dan rekod pada peranti ini masih tersedia.',
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          // Choose first; the cards below describe the chosen concept.
          Text('Pilih konsep latihan', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              _ConceptChoice(
                label: 'Cadangan anda',
                selected: _concept == null,
                onPressed: _busy ? null : () => setState(() => _concept = null),
              ),
              for (final c in data.catalog.concepts.values)
                _ConceptChoice(
                  key: Key('personal-concept-${c.id}'),
                  label: c.title,
                  detail: _progressLabel(progress[c.id]),
                  selected: _concept == c.id,
                  onPressed: _busy
                      ? null
                      : () => setState(() => _concept = c.id),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: AppSpacing.cardPadding,
            decoration: const BoxDecoration(
              color: AppColors.primary,
              borderRadius: AppRadius.extraLarge,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.psychology_outlined,
                  color: AppColors.accentGold,
                  size: 30,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  concept == null ? 'Mulakan dengan asas graf' : concept.title,
                  style: textTheme.headlineSmall?.copyWith(
                    color: AppColors.textOnPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  plan.confusionNote ??
                      (plan.evidence.isEmpty
                          ? 'Soalan untuk mengenali petunjuk dalam arahan graf dan carta.'
                          : '${plan.evidence.length} soalan dalam rekod jawapan anda memerlukan latihan pada konsep ini.'),
                  style: textTheme.bodyLarge?.copyWith(
                    color: AppColors.textOnPrimary,
                  ),
                ),
                if (plan.evidence.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    plan.isInitialSuggestion
                        ? 'Cadangan awal berdasarkan rekod terhad.'
                        : 'Pola kesilapan muncul pada beberapa soalan.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textOnPrimary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          PersonalPracticeSurface(
            child: Padding(
              padding: AppSpacing.cardPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Petunjuk untuk diperhatikan',
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    concept?.summary ??
                        'Baca ukuran, unit, kategori, masa dan sama ada jumlah bersama pecahan diperlukan.',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  for (final cue
                      in concept?.cues ??
                          const [
                            'Kenal pasti perkara yang diminta dalam arahan.',
                            'Gunakan keseluruhan struktur data, bukan satu kata kunci sahaja.',
                            'Semak pilihan jawapan sebelum memilih media.',
                          ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 20,
                            color: AppColors.actionBlue,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(child: Text(cue)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final draft in data.drafts) ...[
            if (data.isOutdated(draft))
              _OutdatedDraftCard(
                key: Key('personal-outdated-draft-${draft.id}'),
                onDiscard: _busy ? null : () => _discard(draft.id),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: Key('personal-practice-resume-${draft.id}'),
                      onPressed: _busy
                          ? null
                          : () => _open(
                              sessionId: draft.id,
                              failureMessage:
                                  'Draf latihan belum dapat dibuka. Sila cuba semula.',
                            ),
                      icon: const Icon(Icons.play_circle_outline),
                      label: Text(
                        'Sambung latihan · ${draft.answeredCount}/${draft.questionIds.length} dijawab',
                      ),
                    ),
                  ),
                  IconButton(
                    key: Key('personal-draft-discard-${draft.id}'),
                    tooltip: 'Buang draf latihan',
                    onPressed: _busy ? null : () => _discard(draft.id),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (counts.length > 1) ...[
            Text('Bilangan soalan', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            SegmentedButton<int>(
              key: const Key('personal-practice-count'),
              showSelectedIcon: false,
              segments: [
                for (final n in counts)
                  ButtonSegment(value: n, label: Text('$n')),
              ],
              selected: {count},
              onSelectionChanged: _busy
                  ? null
                  : (value) => setState(() => _count = value.single),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          FilledButton.icon(
            key: const Key('personal-practice-start'),
            onPressed: _busy || data.drafts.isNotEmpty
                ? null
                : () => _open(plan: plan),
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text('Mulakan $count soalan latihan'),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            // Explain why the start button is disabled instead of leaving the
            // learner guessing.
            data.drafts.isNotEmpty
                ? 'Selesaikan atau buang draf di atas sebelum memulakan latihan baharu.'
                : 'Soalan daripada bank latihan sedia ada. Rekod latihan peribadi disimpan pada peranti ini.',
            key: const Key('personal-practice-start-hint'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.secondaryText),
          ),
          if (history.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            Text('Latihan terkini', style: textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            for (final session in _showAllHistory ? history : history.take(3))
              PersonalPracticeSurface(
                child: ListTile(
                  contentPadding: AppSpacing.cardPadding,
                  title: Text(
                    data.catalog.concepts[session.conceptId]?.title ??
                        'Asas graf dan carta',
                  ),
                  subtitle: Text(
                    '${session.correctCount}/${session.questionIds.length} betul · ${_date(session.completedAt!)}',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _busy
                      ? null
                      : () => _open(
                          sessionId: session.id,
                          failureMessage:
                              'Rekod latihan belum dapat dibuka. Sila cuba semula.',
                        ),
                ),
              ),
            if (history.length > 3)
              TextButton(
                key: const Key('personal-history-toggle'),
                onPressed: () =>
                    setState(() => _showAllHistory = !_showAllHistory),
                child: Text(
                  _showAllHistory
                      ? 'Tunjuk kurang'
                      : 'Lihat semua (${history.length})',
                ),
              ),
          ],
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }

  String _progressLabel((int, int)? value) {
    if (value == null) return 'Belum dicuba';
    final (correct, total) = value;
    return '${(correct / total * 100).round()}% betul · $total soalan';
  }

  String _date(DateTime date) {
    final local = date.toLocal();
    return '${local.day}/${local.month}/${local.year}';
  }
}

class _ConceptChoice extends StatelessWidget {
  const _ConceptChoice({
    required this.label,
    required this.selected,
    required this.onPressed,
    this.detail,
    super.key,
  });

  final String label;
  final String? detail;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.sm,
        ),
        foregroundColor: AppColors.primary,
        backgroundColor: selected ? AppColors.softBlue : AppColors.surface,
        side: BorderSide(
          color: selected ? AppColors.actionBlue : AppColors.border,
        ),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.medium),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (selected) ...[
            const Icon(Icons.check_rounded, size: 20),
            const SizedBox(width: AppSpacing.xs),
          ],
          Flexible(
            child: Text.rich(
              TextSpan(
                text: label,
                children: [
                  if (detail != null)
                    TextSpan(
                      text: '\n$detail',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.secondaryText,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _OutdatedDraftCard extends StatelessWidget {
  const _OutdatedDraftCard({required this.onDiscard, super.key});

  final VoidCallback? onDiscard;

  @override
  Widget build(BuildContext context) => Container(
    padding: AppSpacing.cardPadding,
    decoration: BoxDecoration(
      color: AppColors.warningBackground,
      borderRadius: AppRadius.large,
      border: Border.all(color: AppColors.warning),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.update_rounded, color: AppColors.primary),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Soalan dalam draf ini telah dikemas kini',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        const Text(
          'Draf ini tidak boleh disambung kerana beberapa soalannya telah '
          'disemak semula. Buang draf ini untuk memulakan latihan baharu. '
          'Rekod latihan yang sudah selesai tidak terjejas.',
        ),
        const SizedBox(height: AppSpacing.sm),
        FilledButton.icon(
          key: const Key('personal-outdated-draft-discard'),
          onPressed: onDiscard,
          icon: const Icon(Icons.delete_outline_rounded),
          label: const Text('Buang draf dan mula baharu'),
        ),
      ],
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Container(
    padding: AppSpacing.cardPadding,
    decoration: const BoxDecoration(
      color: AppColors.warningBackground,
      borderRadius: AppRadius.large,
    ),
    child: Text(message),
  );
}
