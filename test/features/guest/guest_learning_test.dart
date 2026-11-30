import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/data/guest_learning_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/data/guest_learning_store.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/domain/entities/user_profile_details.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/domain/entities/quiz_mode.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/domain/entities/quiz_session_source.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/domain/entities/quiz_session_validation.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/domain/exceptions/quiz_failure.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late GuestLearningStore store;
  late GuestLearningRepository repo;
  late Map<String, dynamic> catalog;
  GuestLearningRepository reopen() => GuestLearningRepository(
    GuestLearningStore(),
    catalog: Future.value(catalog),
  );
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = GuestLearningStore();
    await store.setActive(true);
    catalog = jsonDecode(File('assets/guest/catalog.json').readAsStringSync());
    repo = GuestLearningRepository(store, catalog: Future.value(catalog));
  });
  Future<String> complete({
    bool wrong = false,
    String topicId = 'topic-s1-02',
  }) async {
    final session = await repo.startQuiz(
      topicId: topicId,
      mode: QuizMode.practice,
      questionCount: 2,
    );
    final answers = <String, int>{};
    for (final q in session.questions) {
      final canonical = (catalog['questions'] as List).firstWhere(
        (v) => v['id'] == q.id,
      );
      answers[q.id] = wrong
          ? ((canonical['correctOptionIndex'] as int) + 1) % 4
          : canonical['correctOptionIndex'];
    }
    await repo.submitQuiz(
      sessionId: session.sessionId,
      sessionSource: QuizSessionSource.standard,
      selectedAnswers: answers,
      elapsedTime: Duration.zero,
      autoSubmitted: false,
    );
    return session.sessionId;
  }

  test(
    'offline catalogue has all topics and valid original questions',
    () async {
      expect(await repo.fetchTopics(), hasLength(13));
      expect(catalog['questions'], hasLength(541));
      for (final q in catalog['questions']) {
        expect(q['options'], hasLength(4));
        expect(q['correctOptionIndex'], inInclusiveRange(0, 3));
      }
      expect((await repo.loadProgress())!.completedQuizzes, 0);
    },
  );
  test(
    'completed quiz, score, topic progress and XP survive restart',
    () async {
      await complete();
      final restarted = reopen();
      expect(
        (await restarted.fetchHistory()).attempts.single.result.correctAnswers,
        2,
      );
      expect((await restarted.loadProgress())!.totalXp, 90);
      expect((await restarted.fetchTopics()).first.completedQuestionCount, 2);
    },
  );

  test(
    'older guest answers stay graded and retired mistakes are archived',
    () async {
      final oldQuestion = {
        'id': 's1-04-q04',
        'topicId': 'topic-s1-04',
        'questionText': 'Versi latihan terdahulu',
        'options': ['I, II dan III', 'I dan IV', 'II dan III', 'III dan IV'],
        'correctOptionIndex': 0,
        'explanation': 'Kunci sesi asal.',
        'shuffleOptions': false,
      };
      final oldRepo = GuestLearningRepository(
        store,
        catalog: Future.value({
          ...catalog,
          'questions': [oldQuestion],
        }),
      );
      final oldSession = await oldRepo.startQuiz(
        topicId: 'topic-s1-04',
        mode: QuizMode.practice,
        questionCount: 1,
      );
      await repo.submitQuiz(
        sessionId: oldSession.sessionId,
        sessionSource: QuizSessionSource.standard,
        selectedAnswers: {'s1-04-q04': 1},
        elapsedTime: Duration.zero,
        autoSubmitted: false,
      );
      final book = await repo.fetchMistakeBookTopic('topic-s1-04');
      expect(book.items.single.isArchived, isTrue);
      expect(book.items.single.correctOptionIndex, 0);
      expect((await repo.fetchMistakeBook()).reviewableCount, 0);
      final newSession = await repo.startQuiz(
        topicId: 'topic-s1-04',
        mode: QuizMode.practice,
        questionCount: 20,
      );
      expect(newSession.questions.map((q) => q.id).toSet().length, 20);
      final activeTopicIds = {
        for (final q in catalog['questions'])
          if (q['topicId'] == 'topic-s1-04') q['id'],
      };
      expect(activeTopicIds, isNot(contains(oldQuestion['id'])));
      expect(
        newSession.questions.every((q) => activeTopicIds.contains(q.id)),
        isTrue,
      );
    },
  );
  test('retrying same submission does not duplicate quiz or XP', () async {
    final id = await complete();
    final original = (await repo.fetchHistory()).attempts.single;
    final again = await repo.submitQuiz(
      sessionId: id,
      sessionSource: QuizSessionSource.standard,
      selectedAnswers: original.result.selectedAnswers,
      elapsedTime: Duration.zero,
      autoSubmitted: false,
    );
    expect(again.attemptId, original.id);
    expect((await repo.fetchHistory()).totalCount, 1);
    expect((await repo.loadProgress())!.totalXp, 90);
  });
  test('mistakes survive restart and reviewing them grants no XP', () async {
    await complete(wrong: true);
    repo = reopen();
    expect((await repo.fetchMistakeBook()).needsReviewCount, 2);
    final review = await repo.startMistakeReview(
      topicId: 'topic-s1-02',
      questionCount: 2,
    );
    final answers = <String, int>{
      for (final q in review.questions)
        q.id: (catalog['questions'] as List).firstWhere(
          (v) => v['id'] == q.id,
        )['correctOptionIndex'],
    };
    final before = (await repo.loadProgress())!.totalXp;
    final result = await repo.submitQuiz(
      sessionId: review.sessionId,
      sessionSource: QuizSessionSource.mistakeReview,
      selectedAnswers: answers,
      elapsedTime: Duration.zero,
      autoSubmitted: false,
    );
    expect(result.earnedXp, 0);
    expect((await repo.fetchMistakeBook()).masteredCount, 2);
    expect((await repo.fetchHistory()).totalCount, 1);
    expect((await repo.loadProgress())!.totalXp, before);
  });
  test('sessions remain resumable after process restart', () async {
    final session = await repo.startQuiz(
      topicId: 'topic-s1-02',
      mode: QuizMode.exam,
      questionCount: 10,
    );
    final state = await reopen().validateQuizSession(
      sessionId: session.sessionId,
    );
    expect(state.status, QuizSessionServerStatus.active);
    expect(state.questionCount, 10);
    expect(state.expiresAt!.difference(state.createdAt!).inSeconds, 900);
  });
  test('invalid answers cannot create an attempt', () async {
    final session = await repo.startQuiz(
      topicId: 'topic-s1-02',
      mode: QuizMode.practice,
      questionCount: 2,
    );
    await expectLater(
      repo.submitQuiz(
        sessionId: session.sessionId,
        sessionSource: QuizSessionSource.standard,
        selectedAnswers: {'foreign-question': 3},
        elapsedTime: Duration.zero,
        autoSubmitted: false,
      ),
      throwsA(isA<QuizFailure>()),
    );
    expect((await repo.fetchHistory()).totalCount, 0);
  });
  test('semester changes do not reset local learning', () async {
    await complete();
    final before = (await repo.loadProgress())!;
    await repo.updateProfile(
      userId: before.userId,
      details: const UserProfileDetails(
        displayName: 'Tetamu',
        semesterLabel: 'Semester 2',
      ),
    );
    final after = (await reopen().loadProgress())!;
    expect(after.semesterLabel, 'Semester 2');
    expect(after.totalXp, before.totalXp);
    expect((await repo.fetchTopics()).length, 13);
  });
  test(
    'signup binds journal to one account and survives confirmation wait',
    () async {
      await complete();
      await store.bindToAccount('account-a');
      await store.bindToAccount('account-b');
      expect(await GuestLearningStore().pendingTransfer('account-b'), isNull);
      expect(
        (await GuestLearningStore().pendingTransfer('account-a'))!['attempts'],
        hasLength(1),
      );
      await store.setActive(false);
      expect(await store.pendingTransfer('account-a'), isNotNull);
    },
  );
  test('only matching receipt acknowledgement completes transfer', () async {
    await complete();
    await store.bindToAccount('account-a');
    final pending = (await store.pendingTransfer('account-a'))!;
    await expectLater(
      store.acknowledgeTransfer('account-b', pending['id']),
      throwsStateError,
    );
    expect(await store.pendingTransfer('account-a'), isNotNull);
    await store.acknowledgeTransfer('account-a', pending['id']);
    expect(await store.pendingTransfer('account-a'), isNull);
    await store.setActive(true);
    expect((await repo.fetchHistory()).totalCount, 0);
  });
  test(
    'concurrent durable journal mutations do not overwrite each other',
    () async {
      await Future.wait(
        List.generate(
          50,
          (_) => store.access((d) {
            d['counter'] = (d['counter'] as int? ?? 0) + 1;
          }, save: true),
        ),
      );
      expect(await store.access((d) => d['counter']), 50);
    },
  );
  test('corrupt data is retained and never silently replaced', () async {
    SharedPreferences.setMockInitialValues({GuestLearningStore.key: '{broken'});
    await expectLater(
      GuestLearningStore().setActive(true),
      throwsFormatException,
    );
    expect(
      (await SharedPreferences.getInstance()).getString(GuestLearningStore.key),
      '{broken',
    );
  });
  test('analytics use completed standard quizzes only', () async {
    await complete();
    expect((await repo.fetchAnalytics()).performances.first.attemptCount, 1);
    expect((await repo.fetchAnalytics()).performances.first.totalQuestions, 2);
  });
  test(
    'history deletion preserves lifetime learning and mistake state',
    () async {
      final id = await complete(wrong: true);
      final xp = (await repo.loadProgress())!.totalXp;
      await repo.deleteAttempt(id);
      expect((await repo.fetchHistory()).totalCount, 0);
      expect((await repo.fetchAnalytics()).performances.first.attemptCount, 0);
      expect((await repo.loadProgress())!.totalXp, xp);
      expect((await repo.fetchMistakeBook()).needsReviewCount, 2);
      expect(await repo.clearHistory(), 0);
    },
  );
  test('reset removes history, local XP and mistakes', () async {
    await complete(wrong: true);
    await repo.clearProgress();
    expect((await repo.loadProgress())!.totalXp, 0);
    expect((await repo.fetchMistakeBook()).isEmpty, true);
    expect((await repo.fetchHistory()).totalCount, 0);
  });
  test('local account deletion wipes only its own guest archive', () async {
    await complete();
    await store.bindToAccount('account-a');
    await store.clearForDeletedAccount('account-b');
    expect((await repo.fetchHistory()).totalCount, 1);
    await store.clearForDeletedAccount('account-a');
    expect((await repo.fetchHistory()).totalCount, 0);
    expect(await store.active, false);
  });

  for (final semester in [2, 3]) {
    test(
      'Semester $semester offline IDs, options and keys match the server seed',
      () async {
        final source =
            jsonDecode(
                  File(
                    'content/semester$semester/question-bank.json',
                  ).readAsStringSync(),
                )
                as Map<String, dynamic>;
        final topics = (await repo.fetchTopics())
            .where((topic) => topic.semester == semester)
            .toList();
        expect(topics, hasLength(semester == 2 ? 1 : 5));
        expect(
          topics.fold<int>(0, (sum, t) => sum + t.questionCount),
          semester == 2 ? 148 : 154,
        );
        final offline = <String, dynamic>{
          for (final q in catalog['questions']) q['id']: q,
        };
        final revision =
            jsonDecode(
                  File(
                    'content/semester$semester/semakan-2026.json',
                  ).readAsStringSync(),
                )
                as Map<String, dynamic>;
        final november =
            jsonDecode(File('content/semakan-2026-11.json').readAsStringSync())
                as Map<String, dynamic>;
        final retired = {
          ...(revision['retired'] as List),
          ...(november['retired'] as List),
        };
        expect(offline.keys.where(retired.contains), isEmpty);
        for (final q in [...source['questions'], ...revision['questions']]) {
          if ([
            'topic-s2-02',
            'topic-s2-03',
            'topic-s3-06',
          ].contains(q['topicId'])) {
            expect(offline.containsKey(q['id']), isFalse);
            continue;
          }
          if (retired.contains(q['id'])) continue;
          for (final field in [
            'topicId',
            'questionText',
            'options',
            'shuffleOptions',
            'correctOptionIndex',
            'explanation',
          ]) {
            expect(
              offline[q['id']][field],
              q[field],
              reason: '${q['id']} $field',
            );
          }
        }
      },
    );

    test(
      'Semester $semester supports 10/20 practice/exam, restart and transfer journal',
      () async {
        final canonical = <String, dynamic>{
          for (final q in catalog['questions']) q['id']: q,
        };
        final topics = (await repo.fetchTopics()).where(
          (t) => t.semester == semester,
        );
        for (final topic in topics) {
          for (final count in [10, 20]) {
            for (final mode in QuizMode.values) {
              final session = await repo.startQuiz(
                topicId: topic.id,
                mode: mode,
                questionCount: count,
              );
              expect(session.questions, hasLength(count));
              expect(
                session.questions.map((q) => q.id).toSet(),
                hasLength(count),
              );
              final answers = <String, int>{
                for (final q in session.questions)
                  q.id: canonical[q.id]['correctOptionIndex'] as int,
              };
              final first = session.questions.first.id;
              answers[first] = (answers[first]! + 1) % 4;
              final submitted = await repo.submitQuiz(
                sessionId: session.sessionId,
                sessionSource: QuizSessionSource.standard,
                selectedAnswers: answers,
                elapsedTime: Duration.zero,
                autoSubmitted: false,
              );
              expect(submitted.result.correctAnswers, count - 1);
              expect(
                submitted.result.questions.every(
                  (q) => q.explanation.isNotEmpty,
                ),
                true,
              );
            }
          }
        }
        final restarted = reopen();
        final history = await restarted.fetchHistory();
        expect(history.totalCount, topics.length * 4);
        expect(
          history.attempts.fold<int>(
            0,
            (sum, a) => sum + a.result.questions.length,
          ),
          topics.length * 60,
        );
        expect(
          (await restarted.fetchMistakeBook()).needsReviewCount,
          greaterThan(0),
        );
        expect(
          (await restarted.fetchAnalytics()).performances
              .where((p) => p.semester == semester)
              .every((p) => p.attemptCount == 4),
          true,
        );
        await store.bindToAccount('semester$semester-transfer');
        final pending = await store.pendingTransfer(
          'semester$semester-transfer',
        );
        expect(pending!['attempts'], hasLength(topics.length * 4));
      },
    );
  }

  test(
    'catalog upgrade retains existing Semester 1 progress and draft',
    () async {
      final legacy = <String, dynamic>{
        'schemaVersion': 1,
        'topics': (catalog['topics'] as List)
            .where((t) => t['semester'] == 1)
            .toList(),
        'questions': (catalog['questions'] as List)
            .where((q) => (q['topicId'] as String).startsWith('topic-s1-'))
            .toList(),
      };
      repo = GuestLearningRepository(store, catalog: Future.value(legacy));
      await complete();
      final draft = await repo.startQuiz(
        topicId: 'topic-s1-02',
        mode: QuizMode.practice,
        questionCount: 10,
      );
      final before = (await repo.loadProgress())!;
      final upgraded = reopen();
      final after = (await upgraded.loadProgress())!;
      expect(after.totalXp, before.totalXp);
      expect(after.completedQuizzes, before.completedQuizzes);
      expect(
        (await upgraded.fetchHistory()).attempts.single.result.correctAnswers,
        2,
      );
      expect(
        (await upgraded.validateQuizSession(
          sessionId: draft.sessionId,
        )).canResume,
        true,
      );
      expect(
        (await upgraded.fetchTopics()).where((t) => t.semester == 3),
        hasLength(5),
      );
    },
  );

  test(
    'learning on a topic later held back survives the catalogue update',
    () async {
      // S1-01 Kemahiran Insaniah is held back; guests may already have
      // attempts and mistakes on it from an older catalogue.
      final held = jsonDecode(
        File('test/fixtures/held_topic_s1_01.json').readAsStringSync(),
      );
      final legacy = <String, dynamic>{
        'schemaVersion': 1,
        'topics': [...held['topics'], ...catalog['topics']],
        'questions': [...held['questions'], ...catalog['questions']],
      };
      final current = catalog;
      catalog = legacy;
      repo = GuestLearningRepository(store, catalog: Future.value(legacy));
      await complete(wrong: true, topicId: 'topic-s1-01');
      final before = (await repo.loadProgress())!;

      catalog = current;
      final upgraded = reopen();
      final after = (await upgraded.loadProgress())!;
      expect(after.totalXp, before.totalXp);
      expect(after.completedQuizzes, before.completedQuizzes);
      expect((await upgraded.fetchHistory()).totalCount, 1);
      await upgraded.fetchMistakeBook();
      final topics = await upgraded.fetchTopics();
      expect(topics.map((t) => t.id), isNot(contains('topic-s1-01')));
      expect(topics, hasLength(13));
    },
  );
}
