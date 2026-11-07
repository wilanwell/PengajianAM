import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/core/presentation/widgets/current_user_avatar.dart';
import 'package:pengajian_am_stpm_objektif/core/presentation/widgets/user_avatar.dart';
import 'package:pengajian_am_stpm_objektif/features/home/presentation/widgets/home_header.dart';
import 'package:pengajian_am_stpm_objektif/features/leaderboard/domain/entities/leaderboard_entry.dart';
import 'package:pengajian_am_stpm_objektif/features/leaderboard/presentation/widgets/leaderboard_podium.dart';
import 'package:pengajian_am_stpm_objektif/features/leaderboard/presentation/widgets/leaderboard_rank_tile.dart';
import 'package:pengajian_am_stpm_objektif/features/profile/presentation/providers/profile_photo_providers.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/domain/entities/user_progress.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/presentation/controllers/user_progress_controller.dart';

const _own = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.png';
const _other = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb.png';
const _replacement = 'cccccccccccccccccccccccccccccccc.png';
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAYAAABytg0kAAAAEUlEQVR4nGOQTDnxH4QZYAwAS3YJEWsXQjwAAAAASUVORK5CYII=',
);

class _Progress extends UserProgressController {
  @override
  UserProgress build() => super.build().copyWith(
    userId: 'user-1',
    displayName: 'Aina',
    photoPath: _own,
  );
  void changePhoto(String? path) {
    state = state.copyWith(photoPath: path, clearPhotoPath: path == null);
  }
}

class _Headers extends Fake implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}
}

class _Client extends Fake implements HttpClient {
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _Request();
}

class _Request extends Fake implements HttpClientRequest {
  @override
  HttpHeaders get headers => _Headers();
  @override
  Future<HttpClientResponse> close() async => _Response();
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  @override
  int get statusCode => 200;
  @override
  int get contentLength => _png.length;
  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.value(_png).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'real photo pixels render in home, navigation, podium and list; replacement wins over cached entry',
    (tester) async {
      debugNetworkImageHttpClientProvider = _Client.new;
      addTearDown(() {
        debugNetworkImageHttpClientProvider = null;
        PaintingBinding.instance.imageCache.clear();
      });
      await tester.binding.setSurfaceSize(const Size(430, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final controller = _Progress();
      const ownEntry = LeaderboardEntry(
        userId: 'period-own',
        nickname: 'Aina',
        rank: 1,
        xp: 100,
        isCurrentUser: true,
        photoPath: _own,
      );
      const otherEntry = LeaderboardEntry(
        userId: 'period-other',
        nickname: 'Pelajar-B222',
        rank: 2,
        xp: 50,
        photoPath: _other,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userProgressControllerProvider.overrideWith(() => controller),
            profilePhotoUrlProvider.overrideWith(
              (ref, path) async => 'https://example.com/$path',
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  HomeHeader(
                    displayName: 'Aina',
                    semesterLabel: 'Semester 1',
                    photoPath: _own,
                  ),
                  CurrentUserAvatar(radius: 13),
                  LeaderboardPodium(entries: [ownEntry, otherEntry]),
                  LeaderboardRankTile(entry: ownEntry),
                  LeaderboardRankTile(entry: otherEntry),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        final context = tester.element(find.byType(HomeHeader));
        for (final path in [_own, _other, _replacement]) {
          for (final radius in [28, 13, 29, 25, 20]) {
            final width = (radius * 2 * MediaQuery.devicePixelRatioOf(context))
                .ceil()
                .clamp(16, 512);
            await precacheImage(
              ResizeImage.resizeIfNeeded(
                width,
                null,
                NetworkImage('https://example.com/$path'),
              ),
              context,
            );
          }
        }
      });
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsNWidgets(6));
      expect(find.byType(RawImage), findsNWidgets(6));
      expect(
        tester
            .widgetList<RawImage>(find.byType(RawImage))
            .every((image) => image.image != null),
        isTrue,
      );
      expect(find.text('AI'), findsNothing);
      final avatars = tester.widgetList<UserAvatar>(find.byType(UserAvatar));
      expect(
        avatars.where((avatar) => avatar.photoPath == _other),
        hasLength(2),
      );
      controller.changePhoto(_replacement);
      await tester.pumpAndSettle();
      expect(
        tester
            .widgetList<UserAvatar>(find.byType(UserAvatar))
            .where((avatar) => avatar.photoPath == _replacement),
        hasLength(3),
      );
      expect(
        tester
            .widgetList<Image>(find.byType(Image))
            .where(
              (image) =>
                  image.image is ResizeImage &&
                  ((image.image as ResizeImage).imageProvider as NetworkImage)
                      .url
                      .contains(_replacement),
            ),
        hasLength(3),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      debugNetworkImageHttpClientProvider = null;
    },
  );

  testWidgets(
    'a failed private photo request falls back safely without a broken layout',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profilePhotoUrlProvider.overrideWith(
              (ref, path) async => throw StateError('Offline'),
            ),
          ],
          child: const MaterialApp(
            home: UserAvatar(
              displayName: 'Aina Najwa',
              avatarId: 'book',
              photoPath: _own,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.menu_book_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
