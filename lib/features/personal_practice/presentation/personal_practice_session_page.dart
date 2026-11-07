import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../app/router/route_names.dart';
import '../../../core/errors/error_reporter.dart';
import '../../quiz/presentation/widgets/quiz_answer_option.dart';
import '../data/personal_practice_repository.dart';
import '../domain/personal_practice_models.dart';
import '../domain/personal_practice_planner.dart';
import 'personal_practice_providers.dart';
import 'personal_practice_surface.dart';
import 'practice_ai_panel.dart';
import 'practice_answer_review.dart';

class PersonalPracticeSessionPage extends ConsumerWidget {
  const PersonalPracticeSessionPage({required this.sessionId, super.key});
  final String sessionId;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(personalPracticeRepositoryProvider)
      .when(
        skipLoadingOnRefresh: false,
        skipLoadingOnReload: false,
        loading: () => Scaffold(
          appBar: AppBar(title: const Text('Latihan Peribadi')),
          body: const Center(child: CircularProgressIndicator()),
        ),
        error: (e, s) => Scaffold(
          appBar: AppBar(title: const Text('Latihan Peribadi')),
          body: _PracticeMessage(
            message:
                'Latihan peribadi belum dapat dimuatkan. '
                'Semak sambungan anda dan cuba semula.',
            actionLabel: 'Cuba Semula',
            onAction: () {
              ref.invalidate(personalPracticeOwnerProvider);
              ref.invalidate(personalPracticeRepositoryProvider);
            },
          ),
        ),
        data: (repo) => _PracticeRunner(
          key: ValueKey('${repo.owner}:$sessionId'),
          repository: repo,
          sessionId: sessionId,
          onSessionStarted: () =>
              ref.invalidate(personalPracticeDashboardProvider),
        ),
      );
}

class _PracticeRunner extends StatefulWidget {
  const _PracticeRunner({
    required this.repository,
    required this.sessionId,
    required this.onSessionStarted,
    super.key,
  });
  final PersonalPracticeRepository repository;
  final VoidCallback onSessionStarted;
  final String sessionId;
  @override
  State<_PracticeRunner> createState() => _PracticeRunnerState();
}

class _PracticeRunnerState extends State<_PracticeRunner> {
  PersonalPracticeSession? _session;
  bool _busy = false;
  bool _loadFailed = false;
  bool _contentChanged = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loadFailed = false;
      _contentChanged = false;
      _session = null;
    });
    try {
      final session = await widget.repository.session(widget.sessionId);
      if (mounted) setState(() => _session = session);
    } on PracticeContentChangedException {
      // Retrying cannot help: the draft must be discarded from the dashboard.
      if (mounted) {
        setState(() {
          _loadFailed = true;
          _contentChanged = true;
        });
      }
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _act(
    Future<PersonalPracticeSession> Function() operation,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final session = await operation();
      if (mounted) setState(() => _session = session);
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Jawapan belum dapat disimpan. Sila cuba semula.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          session?.isCompleted == true
              ? 'Ringkasan Latihan'
              : 'Latihan Peribadi',
        ),
      ),
      body: SafeArea(
        child: _loadFailed
            ? _contentChanged
                  ? _PracticeMessage(
                      message:
                          'Soalan dalam draf ini telah dikemas kini, jadi draf '
                          'tidak boleh disambung. Kembali ke Latihan Peribadi '
                          'untuk membuang draf dan memulakan latihan baharu.',
                      actionLabel: 'Kembali ke Latihan Peribadi',
                      onAction: () => Navigator.of(context).pop(),
                    )
                  : _PracticeMessage(
                      message:
                          'Latihan belum dapat dibuka. Rekod asal masih disimpan.',
                      actionLabel: 'Cuba Semula',
                      onAction: _load,
                    )
            : session == null
            ? const Center(child: CircularProgressIndicator())
            : session.isCompleted
            ? _result(session)
            : _question(session),
      ),
    );
  }

  Widget _question(PersonalPracticeSession session) {
    final question = widget
        .repository
        .catalog
        .questions[session.questionIds[session.currentIndex]]!;
    final options = session.displayedOptions(question);
    final theme = Theme.of(context).textTheme;
    return ListView(
      key: ValueKey('personal-question-${question.id}'),
      padding: AppSpacing.screenPadding,
      children: [
        Text(
          'Soalan ${session.currentIndex + 1} daripada ${session.questionIds.length}',
          style: theme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '${session.answeredCount} dijawab · Jawapan disimpan pada peranti ini',
          style: theme.bodySmall?.copyWith(color: AppColors.secondaryText),
        ),
        const SizedBox(height: AppSpacing.md),
        LinearProgressIndicator(
          value: session.answeredCount / session.questionIds.length,
          minHeight: 5,
        ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(top: AppSpacing.xs),
            child: LinearProgressIndicator(),
          ),
        const SizedBox(height: AppSpacing.lg),
        Text(question.questionText, style: theme.bodyLarge),
        const SizedBox(height: AppSpacing.lg),
        AbsorbPointer(
          absorbing: _busy,
          child: Column(
            children: [
              for (var index = 0; index < options.length; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: QuizAnswerOption(
                    key: Key('personal-answer-$index'),
                    index: index,
                    text: options[index],
                    isSelected: session.answers[question.id] == index,
                    onTap: () => _act(
                      () => widget.repository.answer(
                        session.id,
                        question.id,
                        index,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (session.currentIndex > 0) ...[
          OutlinedButton(
            key: const Key('personal-previous'),
            onPressed: _busy
                ? null
                : () => _act(
                    () => widget.repository.move(
                      session.id,
                      session.currentIndex - 1,
                    ),
                  ),
            child: const Text('Soalan sebelumnya'),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (session.currentIndex < session.questionIds.length - 1)
          FilledButton(
            key: const Key('personal-next'),
            onPressed: _busy || !session.answers.containsKey(question.id)
                ? null
                : () => _act(
                    () => widget.repository.move(
                      session.id,
                      session.currentIndex + 1,
                    ),
                  ),
            child: const Text('Soalan seterusnya'),
          )
        else
          FilledButton(
            key: const Key('personal-submit'),
            onPressed:
                _busy || session.answeredCount != session.questionIds.length
                ? null
                : () => _act(() => widget.repository.complete(session.id)),
            child: const Text('Hantar latihan'),
          ),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }

  /// Starts a new session on the same concept (or the current recommendation)
  /// with the same length when the pool allows it, replacing this result page.
  Future<void> _practiceAgain(PersonalPracticeSession finished) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final dashboard = await widget.repository.dashboard();
      final planner = PersonalPracticePlanner(widget.repository.catalog);
      final concept =
          finished.conceptId ?? planner.recommendedConcept(dashboard.evidence);
      final counts = planner.availableCounts(concept);
      final length = finished.questionIds.length;
      final next = await widget.repository.start(
        planner.plan(
          evidence: dashboard.evidence,
          sessions: dashboard.sessions,
          conceptId: finished.conceptId,
          count: counts.contains(length) ? length : counts.last,
        ),
      );
      widget.onSessionStarted();
      if (!mounted) return;
      context.pushReplacementNamed(
        RouteNames.personalPracticeSession,
        pathParameters: {'sessionId': next.id},
      );
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Latihan baharu belum dapat dimulakan. Sila cuba semula.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _result(PersonalPracticeSession session) {
    final theme = Theme.of(context).textTheme;
    final concept = widget.repository.catalog.concepts[session.conceptId];
    return ListView(
      key: const Key('personal-practice-result'),
      padding: AppSpacing.screenPadding,
      children: [
        const Icon(Icons.task_alt_rounded, color: AppColors.success, size: 48),
        const SizedBox(height: AppSpacing.md),
        Text(
          '${session.correctCount} daripada ${session.questionIds.length} betul',
          textAlign: TextAlign.center,
          style: theme.headlineSmall,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          concept?.title ?? 'Asas graf dan carta',
          textAlign: TextAlign.center,
          style: theme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        const Text(
          'Rekod latihan telah disimpan pada peranti ini. Latihan ini tidak memberikan XP Ranking.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.secondaryText),
        ),
        const SizedBox(height: AppSpacing.lg),
        for (final id in session.questionIds) ...[
          if (widget.repository.catalog.questions.containsKey(id))
            _ReviewCard(
              session: session,
              questionId: id,
              repository: widget.repository,
            )
          else
            _RevisedQuestionReview(
              response: session.responses
                  .where((r) => r['questionId'] == id)
                  .firstOrNull,
            ),
          const SizedBox(height: AppSpacing.md),
        ],
        FilledButton.icon(
          key: const Key('personal-practice-again'),
          onPressed: _busy ? null : () => _practiceAgain(session),
          icon: const Icon(Icons.replay_rounded),
          label: Text(
            session.conceptId == null
                ? 'Latihan seterusnya'
                : 'Latih konsep ini lagi',
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Kembali ke Latihan Peribadi'),
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.session,
    required this.questionId,
    required this.repository,
  });
  final PersonalPracticeSession session;
  final String questionId;
  final PersonalPracticeRepository repository;
  @override
  Widget build(BuildContext context) {
    final q = repository.catalog.questions[questionId]!;
    final selected = session.displayedOptions(q)[session.answers[questionId]!];
    return PracticeAnswerReview(
      question: q,
      selectedAnswer: selected,
      reference: repository.catalog.references.forAnswer(q, selected),
      aiHelp: selected == q.correctAnswerText
          ? null
          : PracticeAiPanel(
              key: ValueKey('${session.id}:${q.id}:$selected'),
              question: q,
              selectedAnswer: selected,
            ),
    );
  }
}

class _PracticeMessage extends StatelessWidget {
  const _PracticeMessage({
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: AppSpacing.screenPadding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: AppSpacing.md),
          FilledButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    ),
  );
}

/// Review of a question that was revised after this record was completed.
/// The live question is gone, so show the answers stored with the record.
class _RevisedQuestionReview extends StatelessWidget {
  const _RevisedQuestionReview({required this.response});

  final Map<String, dynamic>? response;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final selected = response?['selectedAnswer'];
    final correctAnswer = response?['correctAnswer'];
    final correct = response?['correct'] == true;
    return PersonalPracticeSurface(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  correct
                      ? Icons.check_circle_outline_rounded
                      : Icons.cancel_outlined,
                  color: correct ? AppColors.success : AppColors.error,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    correct ? 'Betul' : 'Salah',
                    style: theme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Soalan ini telah disemak semula selepas latihan ini.',
              style: theme.bodySmall?.copyWith(color: AppColors.secondaryText),
            ),
            if (selected is String) ...[
              const SizedBox(height: AppSpacing.sm),
              Text('Jawapan anda: $selected'),
            ],
            if (correctAnswer is String) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text('Jawapan betul: $correctAnswer'),
            ],
          ],
        ),
      ),
    );
  }
}
