import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../quiz/domain/entities/quiz_question.dart';
import '../domain/practice_reference_explanation.dart';
import 'personal_practice_surface.dart';

/// Display only after submission, using the saved option text (not its position).
class PracticeAnswerReview extends StatelessWidget {
  const PracticeAnswerReview({
    required this.question,
    required this.selectedAnswer,
    required this.reference,
    this.aiHelp,
    super.key,
  });
  final QuizQuestion question;
  final String selectedAnswer;
  final PracticeReferenceExplanation? reference;
  final Widget? aiHelp;

  @override
  Widget build(BuildContext context) {
    final correct = selectedAnswer == question.correctAnswerText;
    final text = Theme.of(context).textTheme;
    final notes = reference;
    return PersonalPracticeSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: AppSpacing.cardPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      correct
                          ? Icons.check_circle_outline_rounded
                          : Icons.lightbulb_outline_rounded,
                      color: correct ? AppColors.success : AppColors.primary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        correct ? 'Jawapan tepat' : 'Semak petunjuk arahan',
                        style: text.titleMedium?.copyWith(
                          color: correct
                              ? AppColors.success
                              : AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(question.questionText, style: text.bodyLarge),
                const SizedBox(height: AppSpacing.md),
                Text('Jawapan anda: $selectedAnswer', style: text.bodyMedium),
                const SizedBox(height: AppSpacing.sm),
                // Name the answer key plainly; when the learner was right,
                // say so instead of repeating the same option.
                Text(
                  correct
                      ? 'Jawapan anda betul.'
                      : 'Jawapan betul: ${question.correctAnswerText}',
                  key: const Key('practice-answer-verdict'),
                  style: text.titleSmall?.copyWith(
                    color: correct ? AppColors.success : AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          ExpansionTile(
            key: PageStorageKey('reference-${question.id}-$selectedAnswer'),
            initiallyExpanded: !correct,
            tilePadding: AppSpacing.cardPadding,
            childrenPadding: AppSpacing.cardPadding,
            shape: const Border(),
            collapsedShape: const Border(),
            iconColor: AppColors.primary,
            textColor: AppColors.primary,
            title: Text('Penerangan', style: text.titleMedium),
            children: [
              if (!correct && notes?.selectedDefinition != null) ...[
                _Section(
                  title: 'Mengapa pilihan anda kurang sesuai?',
                  body:
                      '${notes!.selectedDefinition}\n\nKeperluan arahan ini: ${notes.clue}',
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              _Section(
                title: correct
                    ? 'Mengapa jawapan anda betul?'
                    : 'Mengapa jawapan betul itu sesuai?',
                body: question.explanation,
              ),
              if (notes != null) ...[
                const SizedBox(height: AppSpacing.lg),
                Container(
                  width: double.infinity,
                  padding: AppSpacing.cardPadding,
                  decoration: const BoxDecoration(
                    color: AppColors.softBlue,
                    borderRadius: AppRadius.medium,
                  ),
                  child: _Section(title: 'Petunjuk utama', body: notes.clue),
                ),
                const SizedBox(height: AppSpacing.lg),
                _Section(title: 'Semak pemahaman', body: notes.selfCheck),
              ],
              ?aiHelp,
            ],
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.body});
  final String title;
  final String body;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(color: AppColors.primary),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(body, style: Theme.of(context).textTheme.bodyMedium),
      ],
    ),
  );
}
