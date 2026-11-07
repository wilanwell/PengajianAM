import 'dart:math';

import '../../../core/errors/error_reporter.dart';
import '../../guest/data/guest_learning_store.dart' show guestUuid;
import '../../mistake_book/domain/entities/mistake_book_question_item.dart';
import '../../mistake_book/domain/repositories/mistake_book_repository.dart';
import '../domain/personal_practice_models.dart';
import '../domain/personal_practice_planner.dart';
import 'abk_practice_catalog.dart';
import 'personal_practice_store.dart';

/// A draft refers to questions that were revised or retired from the bank.
class PracticeContentChangedException implements Exception {
  const PracticeContentChangedException();

  @override
  String toString() =>
      'Soalan dalam latihan ini telah dikemas kini. Rekod asal masih disimpan.';
}

class PracticeDashboard {
  const PracticeDashboard({
    required this.catalog,
    required this.sessions,
    required this.evidence,
    required this.plan,
    required this.analysisAvailable,
  });
  final AbkPracticeCatalog catalog;
  final List<PersonalPracticeSession> sessions;
  final List<PracticeEvidence> evidence;
  final PracticePlan plan;
  final bool analysisAvailable;
  List<PersonalPracticeSession> get drafts =>
      sessions.where((s) => !s.isCompleted).toList();

  /// Accuracy per concept across completed sessions, counting only
  /// questions that are still in the catalog: conceptId -> (correct, total).
  Map<String, (int, int)> get conceptProgress {
    final progress = <String, (int, int)>{};
    for (final session in sessions.where((s) => s.isCompleted)) {
      for (final response in session.responses) {
        final concept = catalog.conceptByQuestion[response['questionId']];
        if (concept == null) continue;
        final (correct, total) = progress[concept] ?? (0, 0);
        progress[concept] = (
          correct + (response['correct'] == true ? 1 : 0),
          total + 1,
        );
      }
    }
    return progress;
  }

  /// Drafts whose questions were revised; they can only be discarded.
  bool isOutdated(PersonalPracticeSession session) =>
      !session.fitsCatalog(catalog.questions);
  List<PersonalPracticeSession> get completed =>
      sessions.where((s) => s.isCompleted).toList()
        ..sort((a, b) => b.completedAt!.compareTo(a.completedAt!));
}

class PersonalPracticeRepository {
  PersonalPracticeRepository({
    required this.owner,
    required this.catalog,
    required this.store,
    required this.mistakeBook,
    required this.isCurrentOwner,
    Random? random,
  }) : random = random ?? Random.secure();
  final String owner;
  final AbkPracticeCatalog catalog;
  final PersonalPracticeStore store;
  final MistakeBookRepository mistakeBook;
  final Future<bool> Function() isCurrentOwner;
  final Random random;

  Future<void> _ensureOwner() async {
    if (!await isCurrentOwner()) {
      throw StateError('Sesi pembelajaran telah berubah.');
    }
  }

  Future<List<PersonalPracticeSession>> sessions() async {
    await _ensureOwner();
    final value = await store.sessions(owner);
    await _ensureOwner();
    return value;
  }

  Future<PracticeDashboard> dashboard() async {
    final local = await sessions();
    var available = true;
    var mistakes = <MistakeBookQuestionItem>[];
    try {
      // The topic RPC only exists for topics with tracked mistakes. An
      // account with no ABK mistakes is a valid empty baseline, not an outage.
      final overview = await mistakeBook.fetchMistakeBook();
      await _ensureOwner();
      if (overview.topics.any((topic) => topic.topicId == 'topic-s2-01')) {
        mistakes = (await mistakeBook.fetchMistakeBookTopic(
          'topic-s2-01',
        )).items;
      }
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      available = false;
    }
    await _ensureOwner();
    final planner = PersonalPracticePlanner(catalog, random: random);
    final evidence = planner.evidence(mistakes, local);
    return PracticeDashboard(
      catalog: catalog,
      sessions: local,
      evidence: evidence,
      plan: planner.plan(evidence: evidence, sessions: local),
      analysisAvailable: available,
    );
  }

  Future<PersonalPracticeSession> start(PracticePlan plan) async {
    await _ensureOwner();
    if ((await sessions()).any((s) => !s.isCompleted)) {
      throw StateError('Sambung latihan tersimpan dahulu.');
    }
    final ids = plan.questionIds;
    if (!practiceQuestionCounts.contains(ids.length) ||
        ids.toSet().length != ids.length ||
        ids.any((id) => !catalog.questions.containsKey(id)) ||
        (plan.concept != null &&
            ids.any(
              (id) => catalog.conceptByQuestion[id] != plan.concept!.id,
            ))) {
      throw const FormatException('Set latihan tidak sepadan dengan konsep.');
    }
    final id = guestUuid();
    final value = PersonalPracticeSession(
      id: id,
      contentVersion: catalog.version,
      createdAt: DateTime.now().toUtc(),
      conceptId: plan.concept?.id,
      questionIds: List.unmodifiable(ids),
      optionOrders: Map.unmodifiable(
        {
          for (final q in ids) q: ([0, 1, 2, 3]..shuffle(random)),
        }.map((k, v) => MapEntry(k, List<int>.unmodifiable(v))),
      ),
      answers: const {},
    );
    final saved = await store.update(
      owner,
      id,
      (old) => old ?? value,
      isCurrentOwner: isCurrentOwner,
      requireNoDraft: true,
    );
    await _ensureOwner();
    return saved;
  }

  void _validate(PersonalPracticeSession session) {
    if (!session.fitsCatalog(catalog.questions)) {
      throw const PracticeContentChangedException();
    }
  }

  /// Opens a session. Completed records are read-only and are returned even
  /// when some questions were later revised, so learners keep their history;
  /// the result view falls back to the stored responses for those questions.
  Future<PersonalPracticeSession> session(String id) async {
    final list = await sessions();
    final match = list.where((s) => s.id == id).firstOrNull;
    if (match == null) throw StateError('Latihan tersimpan tidak ditemui.');
    if (!match.isCompleted) _validate(match);
    return match;
  }

  Future<void> discardDraft(String id) async {
    await _ensureOwner();
    await store.discardDraft(owner, id, isCurrentOwner: isCurrentOwner);
    await _ensureOwner();
  }

  Future<PersonalPracticeSession> answer(
    String id,
    String questionId,
    int selected,
  ) => _update(id, (s) {
    if (s.isCompleted) throw StateError('Latihan ini sudah dihantar.');
    if (!s.questionIds.contains(questionId) || selected < 0 || selected > 3) {
      throw const FormatException('Pilihan jawapan tidak sah.');
    }
    return s.copyWith(
      answers: Map.unmodifiable({...s.answers, questionId: selected}),
    );
  });

  Future<PersonalPracticeSession> move(String id, int index) =>
      _update(id, (s) {
        if (index < 0 || index >= s.questionIds.length) {
          throw const FormatException('Soalan tidak tersedia.');
        }
        return s.isCompleted ? s : s.copyWith(currentIndex: index);
      });

  Future<PersonalPracticeSession> complete(String id) => _update(id, (s) {
    if (s.isCompleted) {
      return s; // Idempotent; answers cannot be edited after scoring.
    }
    if (s.answeredCount != s.questionIds.length) {
      throw StateError('Jawab semua soalan dahulu.');
    }
    final responses = [
      for (final qid in s.questionIds)
        {
          'questionId': qid,
          'conceptId': catalog.conceptByQuestion[qid],
          'correct': s.answerIsCorrect(catalog.questions[qid]!),
          'selectedAnswer': s.displayedOptions(
            catalog.questions[qid]!,
          )[s.answers[qid]!],
          'correctAnswer': catalog.questions[qid]!.correctAnswerText,
        },
    ];
    final correct = responses.where((r) => r['correct'] == true).length;
    return s.copyWith(
      completedAt: DateTime.now().toUtc(),
      correctCount: correct,
      responses: List.unmodifiable(responses),
    );
  });

  Future<PersonalPracticeSession> _update(
    String id,
    PersonalPracticeSession Function(PersonalPracticeSession) transform,
  ) async {
    final result = await store.update(owner, id, (s) {
      if (s == null) throw StateError('Latihan tersimpan tidak ditemui.');
      _validate(s);
      return transform(s);
    }, isCurrentOwner: isCurrentOwner);
    await _ensureOwner();
    return result;
  }
}
