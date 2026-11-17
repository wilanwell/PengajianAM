import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/account_offline/data/account_learning_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/account_offline/data/account_learning_store.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/data/guest_learning_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/domain/entities/user_progress.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/domain/entities/quiz_mode.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/domain/entities/quiz_session_source.dart';
import 'package:sembast/sembast_memory.dart';

class FakeServer extends GuestLearningRepository {
  FakeServer(super.store, {required super.catalog});
  final receipts = <String>{};
  final requests = <String>[];
  bool failSnapshot = false;
  Future<void> Function()? duringImport;
  @override
  Future<UserProgress?> loadProgress() async {
    if (failSnapshot) throw StateError('snapshot unavailable');
    return (await super.loadProgress())!.copyWith(
      userId: 'alice',
      displayName: 'Alice',
      email: 'alice@example.test',
      totalXp: 100 + receipts.length * 90,
    );
  }

  Future<Object?> importAttempts(List<dynamic> attempts) async {
    for (final attempt in attempts) {
      requests.add(attempt['id'] as String);
      if (receipts.add(attempt['id'] as String)) {
        await store.writeLearning((d) => (d['attempts'] as List).add(attempt));
      }
    }
    await duringImport?.call();
    return {'acceptedCount': attempts.length};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Database db;
  late AccountLearningStore store;
  late FakeServer server;
  late Map<String, dynamic> catalog;
  late String current;
  late bool offline;
  AccountLearningRepository reopen() => AccountLearningRepository(
    store,
    backend: AccountLearningBackend(
      quiz: server,
      topics: server,
      progress: server,
      history: server,
      mistakes: server,
      analytics: server,
      importAttempts: server.importAttempts,
    ),
    isOffline: () => offline,
    catalog: Future.value(catalog),
  );
  setUp(() async {
    db = await newDatabaseFactoryMemory().openDatabase('repository');
    current = 'alice';
    offline = true;
    catalog = jsonDecode(File('assets/guest/catalog.json').readAsStringSync());
    store = AccountLearningStore(db, 'alice', () => current);
    server = FakeServer(
      AccountLearningStore(db, 'server', () => 'server'),
      catalog: Future.value(catalog),
    );
  });
  tearDown(() => db.close());
  Future<String> complete(AccountLearningRepository repo) async {
    final session = await repo.startQuiz(
      topicId: 'topic-s1-02',
      mode: QuizMode.practice,
      questionCount: 2,
    );
    final submission = await repo.submitQuiz(
      sessionId: session.sessionId,
      sessionSource: QuizSessionSource.standard,
      selectedAnswers: {
        for (final q in session.questions)
          q.id:
              (((catalog['questions'] as List).firstWhere(
                        (v) => v['id'] == q.id,
                      )['correctOptionIndex']
                      as int) +
                  1) %
              q.options.length,
      },
      elapsedTime: const Duration(seconds: 10),
      autoSubmitted: false,
    );
    expect(submission.earnedXp, 0);
    return session.sessionId;
  }

  test(
    'offline result survives restart without crediting unverified XP',
    () async {
      final id = await complete(reopen());
      final restored = reopen();
      expect(await restored.pendingCount(), 1);
      expect((await restored.fetchHistory()).attempts.single.id, id);
      expect(
        (await restored.validateQuizSession(sessionId: id)).status.name,
        'submitted',
      );
      expect(server.requests, isEmpty);
    },
  );
  test(
    'server commit followed by failed snapshot retries same receipt only',
    () async {
      final repo = reopen();
      final id = await complete(repo);
      offline = false;
      server.failSnapshot = true;
      await expectLater(repo.synchronize(), throwsStateError);
      expect(await repo.pendingCount(), 1);
      server.failSnapshot = false;
      await repo.synchronize();
      expect(server.requests, [id, id]);
      expect(server.receipts.length, 1);
      expect(await repo.pendingCount(), 0);
      expect((await repo.loadProgress())!.totalXp, 190);
    },
  );
  test('account switch during import keeps pending data isolated', () async {
    final repo = reopen();
    await complete(repo);
    final gate = Completer<void>();
    server.duringImport = () => gate.future;
    offline = false;
    final sync = repo.synchronize();
    await Future<void>.delayed(Duration.zero);
    current = 'bob';
    gate.complete();
    await expectLater(sync, throwsStateError);
    expect(
      await AccountLearningStore(
        db,
        'bob',
        () => current,
      ).access((d) => d['attempts']),
      isEmpty,
    );
    current = 'alice';
    expect(await repo.pendingCount(), 1);
  });
  test(
    'local session remains local when network returns before submit',
    () async {
      final repo = reopen();
      final session = await repo.startQuiz(
        topicId: 'topic-s1-02',
        mode: QuizMode.practice,
        questionCount: 2,
      );
      offline = false;
      await repo.submitQuiz(
        sessionId: session.sessionId,
        sessionSource: QuizSessionSource.standard,
        selectedAnswers: {},
        elapsedTime: Duration.zero,
        autoSubmitted: false,
      );
      expect(await repo.pendingCount(), 1);
      expect(server.requests, isEmpty);
    },
  );
  test('confirmed progress is cached without adding provisional XP', () async {
    final repo = reopen();
    offline = false;
    expect((await repo.loadProgress())!.totalXp, 100);
    offline = true;
    await complete(repo);
    expect((await repo.loadProgress())!.totalXp, 100);
    await expectLater(repo.clearProgress(), throwsStateError);
    expect(await repo.pendingCount(), 1);
  });

  test(
    'offline mistake fallback does not apply pending answers twice',
    () async {
      final repo = reopen();
      await complete(repo);
      final detail = await repo.fetchMistakeBookTopic('topic-s1-02');
      expect(detail.needsReviewCount, 2);
      expect(detail.items.map((i) => i.incorrectCount), everyElement(1));
    },
  );
  test(
    'confirmed mistakes remain available offline after acknowledgement',
    () async {
      final repo = reopen();
      offline = false;
      expect((await repo.fetchMistakeBookTopic('topic-s1-02')).isEmpty, true);
      offline = true;
      await complete(repo);
      offline = false;
      await repo.synchronize();
      offline = true;
      expect(
        (await repo.fetchMistakeBookTopic('topic-s1-02')).needsReviewCount,
        2,
      );
    },
  );
  test('concurrent reconnect events share one sync operation', () async {
    final repo = reopen();
    await complete(repo);
    offline = false;
    await Future.wait([
      repo.synchronize(),
      repo.synchronize(),
      repo.synchronize(),
    ]);
    expect(server.requests.length, 1);
    expect(await repo.pendingCount(), 0);
  });
  test(
    'online session never enters the offline importer after network change',
    () async {
      final repo = reopen();
      offline = false;
      final session = await repo.startQuiz(
        topicId: 'topic-s1-02',
        mode: QuizMode.practice,
        questionCount: 2,
      );
      offline = true;
      await repo.submitQuiz(
        sessionId: session.sessionId,
        sessionSource: QuizSessionSource.standard,
        selectedAnswers: {},
        elapsedTime: Duration.zero,
        autoSubmitted: false,
      );
      expect(await repo.pendingCount(), 0);
      expect(
        await server.store.access((d) => (d['attempts'] as List).length),
        1,
      );
    },
  );
}
