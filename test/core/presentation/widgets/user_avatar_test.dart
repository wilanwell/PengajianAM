import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/core/presentation/widgets/current_user_avatar.dart';
import 'package:pengajian_am_stpm_objektif/core/presentation/widgets/user_avatar.dart';
import 'package:pengajian_am_stpm_objektif/features/home/presentation/widgets/home_header.dart';
import 'package:pengajian_am_stpm_objektif/features/leaderboard/domain/entities/leaderboard_entry.dart';
import 'package:pengajian_am_stpm_objektif/features/leaderboard/presentation/widgets/leaderboard_podium.dart';
import 'package:pengajian_am_stpm_objektif/features/leaderboard/presentation/widgets/leaderboard_rank_tile.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/domain/entities/user_progress.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/presentation/controllers/user_progress_controller.dart';

class _ProgressController extends UserProgressController {
  @override
  UserProgress build() =>
      super.build().copyWith(displayName: 'Aina Najwa', avatarId: 'book');

  void applySavedIdentity(String name, String avatarId) {
    state = state.copyWith(displayName: name, avatarId: avatarId);
  }
}

void main() {
  testWidgets('saved identity updates navigation and cached rankings together', (
    tester,
  ) async {
    final controller = _ProgressController();
    const staleEntry = LeaderboardEntry(
      userId: 'period-entry',
      nickname: 'Old Name',
      rank: 1,
      xp: 100,
      isCurrentUser: true,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userProgressControllerProvider.overrideWith(() => controller),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                CurrentUserAvatar(radius: 13),
                LeaderboardRankTile(entry: staleEntry),
                LeaderboardPodium(entries: [staleEntry]),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.menu_book_rounded), findsNWidgets(3));
    expect(find.byIcon(Icons.school_rounded), findsNothing);

    // Simulates the profile controller publishing a successfully saved choice;
    // cached leaderboard entries deliberately retain the old identity.
    controller.applySavedIdentity('Aina Baharu', 'graduation');
    await tester.pump();
    expect(find.byIcon(Icons.menu_book_rounded), findsNothing);
    expect(find.byIcon(Icons.school_rounded), findsNWidgets(3));

    controller.applySavedIdentity('Aina Baharu', 'initials');
    await tester.pump();
    expect(find.text('AB'), findsNWidgets(3));
    expect(find.text('ON'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home header renders each saved avatar choice', (tester) async {
    for (final avatarId in ['book', 'graduation', 'initials']) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeHeader(
              displayName: 'Aina Najwa',
              semesterLabel: 'Semester 1',
              avatarId: avatarId,
            ),
          ),
        ),
      );
      final avatar = tester.widget<UserAvatar>(find.byType(UserAvatar));
      expect(avatar.avatarId, avatarId);
      if (avatarId == 'initials') {
        expect(find.text('AN'), findsOneWidget);
      } else {
        expect(
          find.byIcon(
            avatarId == 'book' ? Icons.menu_book_rounded : Icons.school_rounded,
          ),
          findsOneWidget,
        );
      }
    }
  });

  testWidgets(
    'other participants use their own persisted choice in podium and list',
    (tester) async {
      const entries = [
        LeaderboardEntry(
          userId: 'one',
          nickname: 'Pelajar-A111',
          rank: 1,
          xp: 200,
          avatarId: 'book',
        ),
        LeaderboardEntry(
          userId: 'two',
          nickname: 'Pelajar-B222',
          rank: 2,
          xp: 100,
          avatarId: 'graduation',
        ),
        LeaderboardEntry(
          userId: 'three',
          nickname: 'Pelajar-C333',
          rank: 3,
          xp: 50,
        ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const LeaderboardPodium(entries: entries),
                ...entries.map((entry) => LeaderboardRankTile(entry: entry)),
              ],
            ),
          ),
        ),
      );
      expect(find.byIcon(Icons.menu_book_rounded), findsNWidgets(2));
      expect(find.byIcon(Icons.school_rounded), findsNWidgets(2));
      expect(find.text('PE'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('initials handle empty and Unicode display names', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Row(
          children: [
            UserAvatar(displayName: '', avatarId: 'initials'),
            UserAvatar(
              displayName: '😀 Pelajar',
              avatarId: 'initials',
              radius: 13,
            ),
          ],
        ),
      ),
    );
    expect(find.text('PA'), findsOneWidget);
    expect(find.text('😀P'), findsOneWidget);
  });
}
