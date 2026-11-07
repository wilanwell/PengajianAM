import 'dart:math';
import '../../mistake_book/domain/entities/mistake_book_question_item.dart';
import '../data/abk_practice_catalog.dart';
import 'personal_practice_models.dart';

class PersonalPracticePlanner {
  PersonalPracticePlanner(this.catalog, {Random? random})
    : random = random ?? Random.secure();
  final AbkPracticeCatalog catalog;
  final Random random;

  List<PracticeEvidence> evidence(
    List<MistakeBookQuestionItem> mistakes,
    List<PersonalPracticeSession> sessions,
  ) {
    final errors = <String, int>{};
    final observedAt = <String, DateTime>{};
    final archived = <String>{};
    final selectedAnswers = <String, String>{};
    final correctAnswers = <String, String>{};
    // Match the stored answer text, not an option index from another shuffle.
    // Archived/mastered or changed question snapshots cannot justify a claim.
    for (final item in mistakes) {
      final q = catalog.questions[item.questionId];
      if (q == null ||
          item.questionText != q.questionText ||
          item.correctAnswerText != q.correctAnswerText ||
          item.options.length != q.options.length ||
          !item.options.toSet().containsAll(q.options)) {
        continue;
      }
      if (item.isArchived) {
        archived.add(item.questionId);
        continue;
      }
      observedAt[item.questionId] = item.isMastered
          ? item.masteredAt ?? item.lastReviewedAt ?? item.lastIncorrectAt
          : item.lastIncorrectAt;
      if (item.needsReview && item.isReviewable) {
        errors[item.questionId] = item.incorrectCount;
        selectedAnswers[item.questionId] = item.selectedAnswerText;
        correctAnswers[item.questionId] = item.correctAnswerText;
      }
    }
    // Results from older catalog versions still count, question by question:
    // retired IDs are skipped, and a stored correct answer that no longer
    // matches the live question cannot justify a claim.
    final completed = sessions.where((s) => s.isCompleted).toList()
      ..sort((a, b) => a.completedAt!.compareTo(b.completedAt!));
    for (final session in completed) {
      for (final response in session.responses) {
        final id = response['questionId'] as String;
        final question = catalog.questions[id];
        final storedCorrect = response['correctAnswer'];
        if (question == null ||
            archived.contains(id) ||
            (storedCorrect is String &&
                storedCorrect != question.correctAnswerText)) {
          continue;
        }
        final previous = observedAt[id];
        if (previous != null && !session.completedAt!.isAfter(previous)) {
          continue;
        }
        observedAt[id] = session.completedAt!;
        if (response['correct'] == true) {
          errors.remove(id);
        } else {
          errors[id] = (errors[id] ?? 0) + 1;
          final selected = response['selectedAnswer'];
          if (selected is String &&
              catalog.questions[id]!.options.contains(selected)) {
            selectedAnswers[id] = selected;
            correctAnswers[id] = catalog.questions[id]!.correctAnswerText;
          }
        }
      }
    }
    return errors.entries
        .map(
          (e) => PracticeEvidence(
            questionId: e.key,
            conceptId: catalog.conceptByQuestion[e.key]!,
            incorrectCount: e.value,
            selectedAnswer: selectedAnswers[e.key],
            correctAnswer: correctAnswers[e.key],
          ),
        )
        .toList();
  }

  /// Session lengths that fit the question pool of [conceptId] (all
  /// concepts when null), so a session never repeats a question.
  List<int> availableCounts(String? conceptId) {
    final pool = conceptId == null
        ? catalog.questions.length
        : catalog.conceptByQuestion.values.where((c) => c == conceptId).length;
    return [
      for (final n in practiceQuestionCounts)
        if (n <= pool) n,
    ];
  }

  /// The concept with the most distinct recorded mistakes (ties: more
  /// repeated errors, then id), or null when there is no evidence.
  String? recommendedConcept(List<PracticeEvidence> evidence) {
    if (evidence.isEmpty) return null;
    int mistakes(String id) => evidence.where((e) => e.conceptId == id).length;
    int repeats(String id) => evidence
        .where((e) => e.conceptId == id)
        .fold<int>(0, (n, e) => n + e.incorrectCount);
    final ids = evidence.map((e) => e.conceptId).toSet().toList()
      ..sort((a, b) {
        final byMistakes = mistakes(b).compareTo(mistakes(a));
        if (byMistakes != 0) return byMistakes;
        final byRepeats = repeats(b).compareTo(repeats(a));
        return byRepeats != 0 ? byRepeats : a.compareTo(b);
      });
    return ids.first;
  }

  PracticePlan plan({
    required List<PracticeEvidence> evidence,
    required List<PersonalPracticeSession> sessions,
    String? conceptId,
    int count = 5,
  }) {
    if (conceptId != null && !catalog.concepts.containsKey(conceptId)) {
      throw const FormatException('Konsep latihan tidak tersedia.');
    }
    conceptId ??= recommendedConcept(evidence);
    // Checked after the recommendation: its pool may be smaller than all.
    if (!availableCounts(conceptId).contains(count)) {
      throw const FormatException('Bilangan soalan tidak tersedia.');
    }
    final seen = <String, int>{};
    for (final session in sessions) {
      for (final id in session.questionIds) {
        seen[id] = (seen[id] ?? 0) + 1;
      }
    }
    final pool =
        catalog.questions.keys
            .where(
              (id) =>
                  conceptId == null ||
                  catalog.conceptByQuestion[id] == conceptId,
            )
            .toList()
          ..shuffle(random);
    pool.sort((a, b) => (seen[a] ?? 0).compareTo(seen[b] ?? 0));
    final focusEvidence = evidence
        .where((e) => e.conceptId == conceptId)
        .toList();
    final reviewIds = focusEvidence.map((e) => e.questionId).toSet();
    final selected = <String>[];
    // At most two familiar mistakes; prefer other approved items to check
    // transfer of the concept. A small pool can still repeat prior questions.
    selected.addAll(pool.where(reviewIds.contains).take(2));
    if (conceptId == null) {
      final usedConcepts = <String>{};
      for (final id in pool) {
        if (usedConcepts.add(catalog.conceptByQuestion[id]!)) selected.add(id);
        if (selected.length == count) break;
      }
    }
    for (final id in pool) {
      if (selected.length == count) break;
      if (!selected.contains(id)) selected.add(id);
    }
    return PracticePlan(
      concept: catalog.concepts[conceptId],
      evidence: List.unmodifiable(focusEvidence),
      questionIds: List.unmodifiable(selected),
    );
  }
}
