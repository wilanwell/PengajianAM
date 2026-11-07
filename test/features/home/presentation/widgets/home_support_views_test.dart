import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/app/theme/app_theme.dart';
import 'package:pengajian_am_stpm_objektif/features/home/presentation/widgets/home_error_view.dart';
import 'package:pengajian_am_stpm_objektif/features/home/presentation/widgets/home_loading_view.dart';

void main() {
  testWidgets(
    'skeleton remains scrollable with 200 percent text on a narrow phone',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Scaffold(body: HomeLoadingView()),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(find.text('Akses Pantas'), 200);
      expect(tester.takeException(), isNull);
      expect(find.text('Akses Pantas'), findsOneWidget);
    },
  );

  testWidgets('HomeLoadingView shows themed skeleton without false data', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: HomeLoadingView())),
    );

    expect(find.byKey(const Key('home-loading-view')), findsOneWidget);

    expect(find.byKey(const Key('home-skeleton-overview')), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(InkWell), findsNothing);
  });

  testWidgets('HomeErrorView memaparkan mesej kegagalan', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeErrorView(
            message: 'Dashboard tidak dapat dimuatkan.',
            onRetry: () {},
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('home-error-view')), findsOneWidget);

    expect(find.byKey(const Key('home-error-message')), findsOneWidget);

    expect(find.text('Dashboard tidak dapat dimuatkan.'), findsOneWidget);

    expect(find.text('Cuba Semula'), findsOneWidget);
  });

  testWidgets('HomeErrorView menjalankan callback retry', (tester) async {
    var retryCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeErrorView(
            message: 'Dashboard tidak dapat dimuatkan.',
            onRetry: () {
              retryCount++;
            },
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('home-error-retry-button')));

    await tester.pump();

    expect(retryCount, 1);
  });
}
