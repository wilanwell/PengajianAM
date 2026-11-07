import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/leaderboard/data/repositories/content_safety_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/leaderboard/domain/entities/leaderboard_entry.dart';
import 'package:pengajian_am_stpm_objektif/features/leaderboard/presentation/controllers/leaderboard_state.dart';
import 'package:pengajian_am_stpm_objektif/features/leaderboard/presentation/pages/community_safety_page.dart';
import 'package:pengajian_am_stpm_objektif/features/leaderboard/presentation/widgets/content_safety_actions.dart';
import 'package:pengajian_am_stpm_objektif/features/leaderboard/presentation/widgets/leaderboard_rank_tile.dart';
import 'package:pengajian_am_stpm_objektif/features/profile/presentation/widgets/profile_content_policy_dialog.dart';

class _Safety extends Fake implements ContentSafetyRepository {
  bool moderator = false;
  bool fail = false;
  int reportReads = 0;
  @override
  Future<List<Map<String, dynamic>>> blockedUsers() async {
    if (fail) throw StateError('offline');
    return [];
  }

  @override
  Future<bool> isModerator() async => moderator;
  @override
  Future<List<Map<String, dynamic>>> reports({
    required bool includeReviewed,
    int offset = 0,
  }) async {
    reportReads++;
    return [
      {
        'id': 'fixture',
        'reason': 'hate',
        'details': 'Synthetic report',
        'status': 'pending',
        'created_at': '2026-10-17T00:00:00Z',
        'restricted': false,
        'actions': [],
      },
    ];
  }
}

void main() {
  testWidgets('report form fits a narrow screen with large text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.6)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const ContentReportDialog(),
              ),
              child: const Text('Report'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Hantar Laporan'), findsOneWidget);
  });
  const other = LeaderboardEntry(
    userId: 'opaque-entry',
    nickname: 'Pelajar-ABCD',
    rank: 4,
    xp: 12,
  );
  test('blocked top-three gaps do not swallow rank four', () {
    const state = LeaderboardState(entries: [other]);
    expect(state.topThree, isEmpty);
    expect(state.remainingEntries, [other]);
  });
  testWidgets('all other participants expose report and block actions', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(body: LeaderboardRankTile(entry: other)),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Lapor atau sekat Pelajar-ABCD'));
    await tester.pumpAndSettle();
    expect(find.text('Lapor pengguna / foto'), findsOneWidget);
    expect(find.text('Sekat pengguna'), findsOneWidget);
  });
  testWidgets('own entry does not expose reporting', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: ContentSafetyActions(
            entry: LeaderboardEntry(
              userId: 'own',
              nickname: 'Saya',
              rank: 1,
              xp: 1,
              isCurrentUser: true,
            ),
          ),
        ),
      ),
    );
    expect(find.byType(PopupMenuButton<String>), findsNothing);
  });
  testWidgets('report dialog returns selected reason and optional details', (
    tester,
  ) async {
    ({String reason, String details})? submitted;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                submitted = await showDialog(
                  context: context,
                  builder: (_) => const ContentReportDialog(),
                );
              },
              child: const Text('Report'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Gangguan pada foto');
    await tester.tap(find.text('Hantar Laporan'));
    await tester.pumpAndSettle();
    expect(submitted, (reason: 'other', details: 'Gangguan pada foto'));
  });
  testWidgets(
    'ordinary user never requests moderator reports; failure is retryable',
    (tester) async {
      final repo = _Safety()..fail = true;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [contentSafetyRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(home: CommunitySafetyPage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Cuba Semula'), findsOneWidget);
      repo.fail = false;
      await tester.tap(find.text('Cuba Semula'));
      await tester.pumpAndSettle();
      expect(find.text('Tiada pengguna disekat.'), findsOneWidget);
      expect(find.text('Semakan moderator'), findsNothing);
      expect(repo.reportReads, 0);
    },
  );
  testWidgets('moderator can inspect pending report and decision choices', (
    tester,
  ) async {
    final repo = _Safety()..moderator = true;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [contentSafetyRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(home: CommunitySafetyPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Synthetic report'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Synthetic report'), findsOneWidget);
    await tester.ensureVisible(find.text('Sekat Muat Naik Foto'));
    await tester.tap(find.text('Sekat Muat Naik Foto'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Sahkan'))
          .onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextField), 'Semakan bukti');
    expect(find.text('Sahkan'), findsOneWidget);
  });
  testWidgets(
    'photo rules require an explicit acceptance and allow cancellation',
    (tester) async {
      bool? accepted;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  accepted = await showProfileContentPolicyDialog(context);
                },
                child: const Text('Upload'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Upload'));
      await tester.pumpAndSettle();
      expect(find.text(profileContentPolicy), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(accepted, false);
      await tester.tap(find.text('Upload'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Saya Setuju & Muat Naik'));
      await tester.pumpAndSettle();
      expect(accepted, true);
    },
  );
}
