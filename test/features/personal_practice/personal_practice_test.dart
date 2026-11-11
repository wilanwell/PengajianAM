import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/data/guest_learning_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/data/guest_learning_store.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/presentation/guest_providers.dart';
import 'package:pengajian_am_stpm_objektif/features/mistake_book/domain/entities/mistake_book_question_item.dart';
import 'package:pengajian_am_stpm_objektif/features/mistake_book/domain/entities/mistake_book_snapshot.dart';
import 'package:pengajian_am_stpm_objektif/features/mistake_book/domain/entities/mistake_book_topic_detail.dart';
import 'package:pengajian_am_stpm_objektif/features/mistake_book/domain/entities/mistake_book_topic_summary.dart';
import 'package:pengajian_am_stpm_objektif/features/mistake_book/domain/repositories/mistake_book_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/personal_practice/data/abk_practice_catalog.dart';
import 'package:pengajian_am_stpm_objektif/features/personal_practice/data/personal_practice_dependencies.dart';
import 'package:pengajian_am_stpm_objektif/features/personal_practice/data/personal_practice_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/personal_practice/data/personal_practice_store.dart';
import 'package:pengajian_am_stpm_objektif/features/personal_practice/domain/personal_practice_models.dart';
import 'package:pengajian_am_stpm_objektif/features/personal_practice/domain/personal_practice_planner.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/domain/entities/quiz_mode.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/domain/entities/quiz_session_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> loadJson(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
AbkPracticeCatalog loadCatalog() => AbkPracticeCatalog.fromJson(
  loadJson('assets/personal_practice/abk_metadata.json'),
  loadJson('assets/guest/catalog.json'),
  referenceData: loadJson('assets/personal_practice/abk_explanations.json'),
);

class PracticeMistakes extends Fake implements MistakeBookRepository {
  List<MistakeBookQuestionItem> items = [];
  bool fail = false;
  bool failDetail = false;
  bool hasOtherTopic = false;
  int detailCalls = 0;
  @override
  Future<MistakeBookSnapshot> fetchMistakeBook() async {
    if (fail) throw StateError('Offline');
    final topics = <MistakeBookTopicSummary>[
      if (items.isNotEmpty)
        MistakeBookTopicSummary(
          topicId: 'topic-s2-01',
          topicCode: 'S2-01',
          topicTitle: 'ABK',
          semester: 2,
          sortOrder: 1,
          needsReviewCount: items.where((i) => i.needsReview).length,
          masteredCount: items.where((i) => i.isMastered).length,
          reviewableCount: items.where((i) => i.isReviewable).length,
          lastMistakeAt: DateTime.utc(2026, 10, 27),
        ),
      if (hasOtherTopic)
        MistakeBookTopicSummary(
          topicId: 'topic-s1-01',
          topicCode: 'S1-01',
          topicTitle: 'Negara',
          semester: 1,
          sortOrder: 1,
          needsReviewCount: 1,
          masteredCount: 0,
          lastMistakeAt: DateTime.utc(2026, 10, 27),
        ),
    ];
    return MistakeBookSnapshot(
      generatedAt: DateTime.utc(2026, 10, 27),
      needsReviewCount: topics.fold(0, (n, t) => n + t.needsReviewCount),
      masteredCount: topics.fold(0, (n, t) => n + t.masteredCount),
      reviewableCount: topics.fold<int>(0, (n, t) => n + t.reviewableCount),
      topics: topics,
    );
  }

  @override
  Future<MistakeBookTopicDetail> fetchMistakeBookTopic(String topicId) async {
    detailCalls++;
    if (fail || failDetail) throw StateError('Detail unavailable');
    if (items.isEmpty) throw StateError('Mistake Book topic was not found.');
    return MistakeBookTopicDetail(
      generatedAt: DateTime.utc(2026, 10, 27),
      topicId: topicId,
      topicCode: 'S2-01',
      topicTitle: 'ABK',
      semester: 2,
      sortOrder: 1,
      needsReviewCount: items.where((i) => i.needsReview).length,
      masteredCount: items.where((i) => i.isMastered).length,
      reviewableCount: items.where((i) => i.isReviewable).length,
      items: items,
    );
  }
}

MistakeBookQuestionItem mistake(
  AbkPracticeCatalog catalog,
  String id, {
  bool reversed = false,
  bool mastered = false,
  bool archived = false,
  bool changed = false,
  int times = 1,
  DateTime? observedAt,
  String? selectedAnswer,
}) {
  final q = catalog.questions[id]!;
  final options = reversed ? q.options.reversed.toList() : q.options;
  final correct = options.indexOf(q.correctAnswerText);
  return MistakeBookQuestionItem(
    questionId: id,
    questionText: changed ? 'Old question' : q.questionText,
    options: options,
    selectedOptionIndex: selectedAnswer == null
        ? (correct + 1) % 4
        : options.indexOf(selectedAnswer),
    correctOptionIndex: correct,
    explanation: q.explanation,
    status: mastered
        ? MistakeBookQuestionStatus.mastered
        : MistakeBookQuestionStatus.needsReview,
    incorrectCount: times,
    reviewCount: 0,
    firstIncorrectAt: DateTime.utc(2026, 10, 26),
    lastIncorrectAt: observedAt ?? DateTime.utc(2026, 10, 26),
    lastReviewedAt: mastered ? observedAt : null,
    masteredAt: mastered ? observedAt : null,
    isReviewable: !mastered && !archived,
  );
}

class PracticeGateway implements GuestImportGateway {
  @override
  String? currentUserId = 'account-a';
  int calls = 0;
  @override
  Future<Object?> importAttempts(String userId, List<dynamic> attempts) async {
    calls++;
    return {'acceptedCount': attempts.length};
  }
}

class _UnreliablePreferences extends Fake implements SharedPreferences {
  final disk = <String, String>{};
  final cache = <String, String>{};
  bool Function(String key, String value)? failWrite;
  @override
  String? getString(String key) => cache[key];
  @override
  Set<String> getKeys() => cache.keys.toSet();
  @override
  Future<bool> setString(String key, String value) async {
    cache[key] = value;
    if (failWrite?.call(key, value) == true) return false;
    disk[key] = value;
    return true;
  }

  @override
  Future<void> reload() async {
    cache
      ..clear()
      ..addAll(disk);
  }

  @override
  Future<bool> remove(String key) async {
    cache.remove(key);
    disk.remove(key);
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AbkPracticeCatalog catalog;
  late PersonalPracticeStore store;
  late PracticeMistakes mistakes;
  late String currentOwner;
  late PersonalPracticeRepository repo;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    catalog = loadCatalog();
    store = PersonalPracticeStore();
    mistakes = PracticeMistakes();
    currentOwner = 'guest:one';
    repo = PersonalPracticeRepository(
      owner: 'guest:one',
      catalog: catalog,
      store: store,
      mistakeBook: mistakes,
      isCurrentOwner: () async => currentOwner == 'guest:one',
      random: Random(10),
    );
  });
  Future<PersonalPracticeSession> finish(
    PersonalPracticeRepository repository,
    PersonalPracticeSession session, {
    int wrong = 1,
  }) async {
    for (var i = 0; i < session.questionIds.length; i++) {
      final id = session.questionIds[i];
      final q = catalog.questions[id]!;
      final correct = session.optionOrders[id]!.indexOf(q.correctOptionIndex);
      await repository.answer(
        session.id,
        id,
        i < wrong ? (correct + 1) % 4 : correct,
      );
    }
    return repository.complete(session.id);
  }

  test(
    'all 140 canonical questions have complete, matching editorial skill tags',
    () {
      expect(catalog.questions, hasLength(140));
      expect(catalog.concepts, hasLength(7));
      // Canonical = original bank with the 2026 review applied: retired
      // questions are replaced by revisions; calculation items are excluded.
      final source = loadJson('content/semester2/question-bank.json');
      final review = loadJson('content/semester2/semakan-2026.json');
      final metadata = loadJson('assets/personal_practice/abk_metadata.json');
      final november = loadJson('content/semakan-2026-11.json');
      final retired = {
        ...(review['retired'] as List),
        ...(november['retired'] as List),
      };
      final excluded = Set<String>.from(
        metadata['excludedQuestionIds'] as List,
      );
      final canonical = [
        for (final q in source['questions'])
          if (!retired.contains(q['id'])) q,
        for (final q in review['questions'])
          if (q['topicId'] == 'topic-s2-01' &&
              !excluded.contains(q['id']) &&
              !retired.contains(q['id']))
            q,
        for (final q in november['questions'])
          if (q['topicId'] == 'topic-s2-01') q,
      ];
      expect(canonical, hasLength(140));
      expect(excluded, hasLength(8));
      for (final q in canonical) {
        final live = catalog.questions[q['id']]!;
        expect(live.correctOptionIndex, q['correctOptionIndex']);
        expect(live.options, q['options']);
        expect(live.questionText, q['questionText']);
        expect(catalog.concepts[catalog.conceptByQuestion[live.id]], isNotNull);
      }
    },
  );
  test(
    'analysis accepts shuffled snapshots and excludes stale, mastered and archived items',
    () {
      final ids = catalog.questions.keys.take(4).toList();
      final planner = PersonalPracticePlanner(catalog, random: Random(1));
      final evidence = planner.evidence([
        mistake(catalog, ids[0], reversed: true),
        mistake(catalog, ids[1], changed: true),
        mistake(catalog, ids[2], mastered: true),
        mistake(catalog, ids[3], archived: true),
      ], []);
      expect(evidence.map((e) => e.questionId), [ids[0]]);
    },
  );
  test(
    'three distinct mistakes determine a focused set with other questions',
    () {
      final ids = catalog.questions.keys
          .where((id) => catalog.conceptByQuestion[id] == 'parts')
          .take(3)
          .toList();
      final planner = PersonalPracticePlanner(catalog, random: Random(4));
      final evidence = planner.evidence(
        ids.map((id) => mistake(catalog, id)).toList(),
        [],
      );
      final plan = planner.plan(evidence: evidence, sessions: []);
      expect(plan.concept!.id, 'parts');
      expect(plan.isInitialSuggestion, false);
      expect(plan.questionIds.toSet(), hasLength(5));
      expect(
        plan.questionIds.every(
          (id) => catalog.conceptByQuestion[id] == 'parts',
        ),
        true,
      );
      expect(plan.questionIds.where(ids.contains).length, lessThanOrEqualTo(2));
    },
  );
  test(
    'one repeated question remains an initial suggestion, not several distinct observations',
    () {
      final planner = PersonalPracticePlanner(catalog);
      final evidence = planner.evidence([
        mistake(catalog, catalog.questions.keys.first, times: 8),
      ], []);
      expect(
        planner.plan(evidence: evidence, sessions: []).isInitialSuggestion,
        true,
      );
    },
  );
  test(
    'empty evidence gives a varied baseline without inventing a weakness',
    () async {
      final dashboard = await repo.dashboard();
      expect(dashboard.plan.concept, isNull);
      expect(dashboard.evidence, isEmpty);
      expect(dashboard.analysisAvailable, true);
      expect(mistakes.detailCalls, 0);
      expect(
        dashboard.plan.questionIds
            .map((id) => catalog.conceptByQuestion[id])
            .toSet(),
        hasLength(5),
      );
    },
  );
  test('network failure is represented separately from no mistakes', () async {
    mistakes.fail = true;
    final dashboard = await repo.dashboard();
    expect(dashboard.analysisAvailable, false);
    expect(dashboard.plan.questionIds, hasLength(5));
  });
  test(
    'other semester mistakes do not produce a false ABK loading warning',
    () async {
      mistakes.hasOtherTopic = true;
      final dashboard = await repo.dashboard();
      expect(dashboard.analysisAvailable, true);
      expect(dashboard.evidence, isEmpty);
      expect(dashboard.plan.questionIds, hasLength(5));
      expect(mistakes.detailCalls, 0);
    },
  );
  test('tracked ABK mistakes are loaded and included in evidence', () async {
    final id = catalog.questions.keys.first;
    mistakes.items = [mistake(catalog, id)];
    final dashboard = await repo.dashboard();
    expect(dashboard.analysisAvailable, true);
    expect(dashboard.evidence.map((e) => e.questionId), contains(id));
    expect(mistakes.detailCalls, 1);
  });
  test('ABK detail failure still reports unavailable analysis', () async {
    mistakes.items = [mistake(catalog, catalog.questions.keys.first)];
    mistakes.failDetail = true;
    final dashboard = await repo.dashboard();
    expect(dashboard.analysisAvailable, false);
    expect(dashboard.plan.questionIds, hasLength(5));
    expect(mistakes.detailCalls, 1);
  });
  test(
    'draft and option order survive restart, then shuffled answers score exactly once',
    () async {
      final draft = await repo.start((await repo.dashboard()).plan);
      final first = draft.questionIds.first;
      await repo.answer(draft.id, first, 2);
      await repo.move(draft.id, 1);
      final restarted = PersonalPracticeRepository(
        owner: repo.owner,
        catalog: catalog,
        store: PersonalPracticeStore(),
        mistakeBook: mistakes,
        isCurrentOwner: () async => true,
      );
      final restored = await restarted.session(draft.id);
      expect(restored.answers[first], 2);
      expect(restored.currentIndex, 1);
      expect(restored.optionOrders, draft.optionOrders);
      final result = await finish(restarted, restored);
      expect(result.correctCount, 4);
      expect(result.percentage, 80);
      expect((await restarted.complete(draft.id)).toJson(), result.toJson());
      expect(await store.sessions(repo.owner), hasLength(1));
      await expectLater(restarted.answer(draft.id, first, 0), throwsStateError);
    },
  );
  test(
    'incomplete submission and foreign question IDs never mutate the draft',
    () async {
      final draft = await repo.start((await repo.dashboard()).plan);
      await expectLater(repo.complete(draft.id), throwsStateError);
      await expectLater(
        repo.answer(draft.id, 'not-assigned', 0),
        throwsFormatException,
      );
      expect((await repo.session(draft.id)).answers, isEmpty);
      expect((await repo.session(draft.id)).completedAt, isNull);
    },
  );
  test('parallel start cannot create two unfinished sessions', () async {
    final plan = (await repo.dashboard()).plan;
    final outcomes = await Future.wait(
      List.generate(2, (_) async {
        try {
          await repo.start(plan);
          return true;
        } catch (_) {
          return false;
        }
      }),
    );
    expect(outcomes.where((v) => v), hasLength(1));
    expect(await store.sessions(repo.owner), hasLength(1));
  });
  test(
    'owner switch blocks old writes and other accounts cannot load the session',
    () async {
      final draft = await repo.start((await repo.dashboard()).plan);
      currentOwner = 'account:b';
      await expectLater(
        repo.answer(draft.id, draft.questionIds.first, 0),
        throwsStateError,
      );
      expect(await store.sessions('account:b'), isEmpty);
      final other = PersonalPracticeRepository(
        owner: 'account:b',
        catalog: catalog,
        store: store,
        mistakeBook: mistakes,
        isCurrentOwner: () async => true,
      );
      await expectLater(other.session(draft.id), throwsStateError);
      expect((await store.sessions('guest:one')).single.answers, isEmpty);
    },
  );
  test('owner change during a queued save prevents commit', () async {
    final draft = await repo.start((await repo.dashboard()).plan);
    var calls = 0;
    await expectLater(
      store.update(
        repo.owner,
        draft.id,
        (old) => old!.copyWith(answers: {draft.questionIds.first: 0}),
        isCurrentOwner: () async => ++calls == 1,
      ),
      throwsStateError,
    );
    expect((await store.sessions(repo.owner)).single.answers, isEmpty);
  });
  test(
    'migration preserves drafts and results, deduplicates retries and refuses another owner',
    () async {
      final draft = await repo.start((await repo.dashboard()).plan);
      await repo.answer(draft.id, draft.questionIds.first, 1);
      await store.migrateGuest('one', 'account-a');
      await store.migrateGuest('one', 'account-a');
      final moved = (await store.sessions('account:account-a')).single;
      expect(moved.answers.length, 1);
      expect(moved.id, draft.id);
      await expectLater(store.sessions('guest:one'), throwsStateError);
      await expectLater(
        store.migrateGuest('one', 'account-b'),
        throwsStateError,
      );
      expect(await store.sessions('account:account-b'), isEmpty);
    },
  );
  test(
    'reset clears only its owner and assigned archives without resurrecting sessions',
    () async {
      await repo.start((await repo.dashboard()).plan);
      await store.migrateGuest('one', 'account-a');
      final other = PersonalPracticeRepository(
        owner: 'account:other',
        catalog: catalog,
        store: store,
        mistakeBook: mistakes,
        isCurrentOwner: () async => true,
      );
      await other.start((await other.dashboard()).plan);
      await store.clearOwner('account:account-a');
      await store.migrateGuest('one', 'account-a');
      expect(await store.sessions('account:account-a'), isEmpty);
      expect(await store.sessions('account:other'), hasLength(1));
    },
  );
  test(
    'guest signup transfers personal results even with no ordinary quiz attempts',
    () async {
      final guest = GuestLearningStore();
      await guest.setActive(true);
      final id = await guest.access((d) => d['id'] as String);
      final local = PersonalPracticeRepository(
        owner: 'guest:$id',
        catalog: catalog,
        store: store,
        mistakeBook: mistakes,
        isCurrentOwner: () async => true,
      );
      final session = await local.start((await local.dashboard()).plan);
      await finish(local, session);
      await guest.bindToAccount('account-a');
      final gateway = PracticeGateway();
      final container = ProviderContainer(
        overrides: [
          guestLearningStoreProvider.overrideWithValue(guest),
          guestImportGatewayProvider.overrideWithValue(gateway),
          personalPracticeStoreProvider.overrideWithValue(store),
        ],
      );
      addTearDown(container.dispose);
      await container
          .read(guestTransferProvider.notifier)
          .transfer('account-a');
      expect(container.read(guestTransferProvider), isNull);
      expect(
        (await store.sessions('account:account-a')).single.correctCount,
        4,
      );
      expect(await guest.pendingTransfer('account-a'), isNull);
      expect(gateway.calls, 0);
    },
  );
  test(
    'personal exercises preserve normal quiz history, XP and guest transfer payload',
    () async {
      final guest = GuestLearningStore();
      await guest.setActive(true);
      final learning = GuestLearningRepository(
        guest,
        catalog: Future.value(loadJson('assets/guest/catalog.json')),
      );
      final quiz = await learning.startQuiz(
        topicId: 'topic-s2-01',
        mode: QuizMode.practice,
        questionCount: 10,
      );
      await learning.submitQuiz(
        sessionId: quiz.sessionId,
        sessionSource: QuizSessionSource.standard,
        selectedAnswers: {for (final q in quiz.questions) q.id: 0},
        elapsedTime: Duration.zero,
        autoSubmitted: false,
      );
      final before = await guest.access(jsonEncode);
      final local = PersonalPracticeRepository(
        owner: 'guest:independent',
        catalog: catalog,
        store: store,
        mistakeBook: learning,
        isCurrentOwner: () async => true,
      );
      await finish(local, await local.start((await local.dashboard()).plan));
      expect(await guest.access(jsonEncode), before);
      expect((await learning.fetchHistory()).totalCount, 1);
    },
  );
  test(
    'older personal success cannot erase a more recent recorded mistake',
    () async {
      final draft = await repo.start((await repo.dashboard()).plan);
      final result = await finish(repo, draft, wrong: 0);
      final id = draft.questionIds.first;
      final fresh = mistake(
        catalog,
        id,
        observedAt: result.completedAt!.add(const Duration(minutes: 1)),
      );
      final evidence = PersonalPracticePlanner(
        catalog,
      ).evidence([fresh], [result]);
      expect(evidence.map((e) => e.questionId), contains(id));
    },
  );
  test(
    'repeated option pairs describe observed answers rather than guessing a misconception',
    () {
      final ids = catalog.questions.keys
          .where(
            (id) =>
                catalog.questions[id]!.correctAnswerText ==
                    'Graf garis komponen' &&
                catalog.questions[id]!.options.contains('Graf garis kompaun'),
          )
          .take(3)
          .toList();
      final planner = PersonalPracticePlanner(catalog);
      final evidence = planner.evidence(
        ids
            .map(
              (id) => mistake(
                catalog,
                id,
                reversed: true,
                selectedAnswer: 'Graf garis kompaun',
              ),
            )
            .toList(),
        [],
      );
      final note = planner
          .plan(evidence: evidence, sessions: [])
          .confusionNote!;
      expect(note, contains('Dalam 3 soalan'));
      expect(note, contains('graf garis kompaun'));
      expect(note, contains('graf garis komponen'));
      expect(
        planner
            .plan(evidence: evidence.take(1).toList(), sessions: [])
            .confusionNote,
        isNull,
      );
    },
  );
  test('later mastered review suppresses an older personal error', () async {
    final draft = await repo.start((await repo.dashboard()).plan);
    final result = await finish(repo, draft);
    final id = draft.questionIds.first;
    final review = mistake(
      catalog,
      id,
      mastered: true,
      observedAt: result.completedAt!.add(const Duration(minutes: 1)),
    );
    final evidence = PersonalPracticePlanner(
      catalog,
    ).evidence([review], [result]);
    expect(evidence.map((e) => e.questionId), isNot(contains(id)));
  });

  test(
    'discard removes only an unfinished draft and preserves completed records',
    () async {
      final first = await repo.start((await repo.dashboard()).plan);
      final result = await finish(repo, first);
      final draft = await repo.start((await repo.dashboard()).plan);
      await expectLater(repo.discardDraft(result.id), throwsStateError);
      await repo.discardDraft(draft.id);
      await repo.discardDraft(draft.id);
      final remaining = await store.sessions(repo.owner);
      expect(remaining, hasLength(1));
      expect(remaining.single.id, result.id);
    },
  );
  test(
    'failed preference save reloads cache and does not claim an answer was saved',
    () async {
      final prefs = _UnreliablePreferences();
      final localStore = PersonalPracticeStore(preferences: () async => prefs);
      final local = PersonalPracticeRepository(
        owner: 'guest:one',
        catalog: catalog,
        store: localStore,
        mistakeBook: mistakes,
        isCurrentOwner: () async => true,
      );
      final draft = await local.start((await local.dashboard()).plan);
      prefs.failWrite = (k, v) => true;
      await expectLater(
        local.answer(draft.id, draft.questionIds.first, 2),
        throwsStateError,
      );
      expect((await local.session(draft.id)).answers, isEmpty);
      prefs.failWrite = null;
      await local.answer(draft.id, draft.questionIds.first, 2);
      expect((await local.session(draft.id)).answers.values, [2]);
    },
  );
  test(
    'partial transfer stays reserved to its account and retry preserves destination edits',
    () async {
      final prefs = _UnreliablePreferences();
      final localStore = PersonalPracticeStore(preferences: () async => prefs);
      final local = PersonalPracticeRepository(
        owner: 'guest:one',
        catalog: catalog,
        store: localStore,
        mistakeBook: mistakes,
        isCurrentOwner: () async => true,
      );
      final draft = await local.start((await local.dashboard()).plan);
      prefs.failWrite = (k, v) =>
          k.endsWith('guest:one') &&
          (jsonDecode(v) as Map)['migratedTo'] != null;
      await expectLater(
        localStore.migrateGuest('one', 'account-a'),
        throwsStateError,
      );
      expect(await localStore.sessions('account:account-a'), hasLength(1));
      await expectLater(
        localStore.migrateGuest('one', 'account-b'),
        throwsStateError,
      );
      await localStore.update(
        'account:account-a',
        draft.id,
        (s) => s!.copyWith(answers: {draft.questionIds.first: 2}),
        isCurrentOwner: () async => true,
      );
      prefs.failWrite = null;
      await localStore.migrateGuest('one', 'account-a');
      expect(
        (await localStore.sessions('account:account-a')).single.answers.values,
        [2],
      );
    },
  );
  test(
    'reset after partial transfer clears its reserved archive before any retry',
    () async {
      final prefs = _UnreliablePreferences();
      final localStore = PersonalPracticeStore(preferences: () async => prefs);
      final local = PersonalPracticeRepository(
        owner: 'guest:one',
        catalog: catalog,
        store: localStore,
        mistakeBook: mistakes,
        isCurrentOwner: () async => true,
      );
      await local.start((await local.dashboard()).plan);
      prefs.failWrite = (k, v) =>
          k.endsWith('guest:one') &&
          (jsonDecode(v) as Map)['migratedTo'] != null;
      await expectLater(
        localStore.migrateGuest('one', 'account-a'),
        throwsStateError,
      );
      prefs.failWrite = null;
      await localStore.clearOwner('account:account-a');
      await localStore.migrateGuest('one', 'account-a');
      expect(await localStore.sessions('account:account-a'), isEmpty);
    },
  );

  group('sessions across catalog revisions', () {
    // A retired ID from the 2026 review, replaced by its -r2 revision.
    const retired = 's2-01-q001';
    Future<PersonalPracticeSession> save(PersonalPracticeSession s) => store
        .update(repo.owner, s.id, (_) => s, isCurrentOwner: () async => true);
    PersonalPracticeSession session(
      String id,
      List<String> ids, {
      bool completed = false,
    }) => PersonalPracticeSession(
      id: id,
      contentVersion: 'abk-2026-10-26-v1',
      createdAt: DateTime.utc(2026, 10, 30),
      conceptId: null,
      questionIds: ids,
      optionOrders: {
        for (final q in ids) q: const [0, 1, 2, 3],
      },
      answers: {for (final q in ids) q: 0},
      completedAt: completed ? DateTime.utc(2026, 10, 31) : null,
      correctCount: completed ? 0 : null,
      responses: completed
          ? [
              for (final q in ids)
                {
                  'questionId': q,
                  'conceptId': catalog.conceptByQuestion[q] ?? 'pairs',
                  'correct': false,
                  'selectedAnswer': 'Graf bar mudah (tunggal)',
                  'correctAnswer':
                      catalog.questions[q]?.correctAnswerText ?? 'Lama',
                },
            ]
          : const [],
    );

    test(
      'older drafts with unchanged questions can still be continued',
      () async {
        final ids = catalog.questions.keys.take(5).toList();
        await save(session('old-draft', ids));
        final opened = await repo.session('old-draft');
        expect(opened.contentVersion, isNot(catalog.version));
        final moved = await repo.move('old-draft', 1);
        expect(moved.currentIndex, 1);
        expect((await repo.dashboard()).isOutdated(opened), isFalse);
      },
    );

    test(
      'a draft with a revised question is flagged and can only be discarded',
      () async {
        final ids = [retired, ...catalog.questions.keys.take(4)];
        await save(session('stale-draft', ids));
        final dashboard = await repo.dashboard();
        expect(dashboard.isOutdated(dashboard.drafts.single), isTrue);
        await expectLater(
          repo.session('stale-draft'),
          throwsA(isA<PracticeContentChangedException>()),
        );
        await expectLater(
          repo.answer('stale-draft', ids[1], 1),
          throwsA(isA<PracticeContentChangedException>()),
        );
        await repo.discardDraft('stale-draft');
        final fresh = await repo.start((await repo.dashboard()).plan);
        expect(fresh.contentVersion, catalog.version);
      },
    );

    test(
      'older completed records stay readable and still inform the analysis',
      () async {
        final kept = catalog.questions.keys
            .where((id) => !id.endsWith('-r2'))
            .take(4)
            .toList();
        await save(session('old-done', [retired, ...kept], completed: true));
        final opened = await repo.session('old-done');
        expect(opened.isCompleted, isTrue);
        final evidence = (await repo.dashboard()).evidence;
        // The retired question is ignored; the unchanged ones still count.
        expect(evidence.map((e) => e.questionId).toSet(), kept.toSet());
      },
    );

    test('a stored correct answer that no longer matches is not evidence', () {
      final id = catalog.questions.keys.first;
      final stale = session('changed', [id], completed: true).copyWith(
        responses: [
          {
            'questionId': id,
            'correct': false,
            'selectedAnswer': catalog.questions[id]!.options.first,
            'correctAnswer': 'Jawapan lama',
          },
        ],
      );
      expect(PersonalPracticePlanner(catalog).evidence([], [stale]), isEmpty);
    });
  });
}
