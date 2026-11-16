import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pengajian_am_stpm_objektif/core/pwa/pwa_listener.dart';
import 'package:pengajian_am_stpm_objektif/core/pwa/pwa_status.dart';

void main() {
  var updates = 0;
  var installs = 0;
  Future<void> mount(WidgetTester tester, PwaStatus status) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pwaEnabledProvider.overrideWithValue(true),
          pwaStatusProvider.overrideWith((ref) => Stream.value(status)),
          pwaActionsProvider.overrideWithValue(
            PwaActions(
              install: () async {
                installs++;
              },
              update: () async {
                updates++;
              },
              retry: () async {},
            ),
          ),
        ],
        child: const MaterialApp(
          home: PwaListener(
            child: Scaffold(body: Center(child: Text('Latihan'))),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    updates = 0;
    installs = 0;
  });

  testWidgets('offline is ready only when the worker has confirmed it', (
    tester,
  ) async {
    await mount(tester, const PwaStatus(preparing: true));
    expect(find.text('Menyediakan latihan offline…'), findsOneWidget);
    expect(find.text('Latihan tetamu sedia offline'), findsNothing);
  });

  testWidgets('confirmed cache offers installation without hiding learning', (
    tester,
  ) async {
    await mount(tester, const PwaStatus(ready: true, canInstall: true));
    expect(find.text('Latihan tetamu sedia offline'), findsOneWidget);
    expect(find.text('Latihan'), findsOneWidget);
    await tester.tap(find.text('Pasang'));
    await tester.pumpAndSettle();
    expect(installs, 1);
  });

  testWidgets('waiting update never reloads without learner confirmation', (
    tester,
  ) async {
    await mount(tester, const PwaStatus(ready: true, updateAvailable: true));
    expect(updates, 0);
    await tester.tap(find.text('Kemas kini'));
    await tester.pumpAndSettle();
    expect(find.text('Muat semula aplikasi?'), findsOneWidget);
    expect(updates, 0);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(updates, 0);
    await tester.tap(find.text('Kemas kini'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Muat semula'));
    await tester.pumpAndSettle();
    expect(updates, 1);
  });

  testWidgets('offline failures remain visible and offer retry', (
    tester,
  ) async {
    await mount(
      tester,
      const PwaStatus(error: 'Ruang storan tidak mencukupi.'),
    );
    expect(find.text('Ruang storan tidak mencukupi.'), findsOneWidget);
    expect(find.text('Cuba semula'), findsOneWidget);
    expect(find.text('Latihan tetamu sedia offline'), findsNothing);
  });

  testWidgets('a competing tab cannot mount learning or auth content', (
    tester,
  ) async {
    await mount(tester, const PwaStatus(tabActive: false, tabBlocked: true));
    expect(find.text('Latihan'), findsNothing);
    expect(find.text('Aplikasi sedang dibuka di tab lain'), findsOneWidget);
    expect(find.text('Cuba semula'), findsOneWidget);
  });

  testWidgets('dialogs work above the real router Navigator', (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: Text('Latihan')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pwaEnabledProvider.overrideWithValue(true),
          pwaStatusProvider.overrideWith(
            (ref) => Stream.value(
              const PwaStatus(ready: true, updateAvailable: true),
            ),
          ),
          pwaActionsProvider.overrideWithValue(
            PwaActions(
              update: () async {
                updates++;
              },
            ),
          ),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (_, child) => PwaListener(
            navigatorKey: router.routerDelegate.navigatorKey,
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cara memasang'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Pasang pada peranti'), findsOneWidget);
    await tester.tap(find.text('Faham'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kemas kini'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.widgetWithText(FilledButton, 'Muat semula'));
    await tester.pumpAndSettle();
    expect(updates, 1);
  });

  for (final width in [360.0, 768.0, 1280.0]) {
    testWidgets('PWA content and actions fit width $width', (tester) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await mount(
        tester,
        const PwaStatus(ready: true, canInstall: true, updateAvailable: true),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(const Key('pwa-content'))).width,
        lessThanOrEqualTo(width > 1100 ? 1100 : width),
      );
    });
  }
}
