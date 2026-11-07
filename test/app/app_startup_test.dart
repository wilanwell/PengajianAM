import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/app/app_startup.dart';
import 'package:pengajian_am_stpm_objektif/core/config/supabase_config.dart';

const _readyApp = MaterialApp(home: Scaffold(body: Text('Ready')));

void main() {
  testWidgets('standard launch loads bundled connection without build flags', (
    tester,
  ) async {
    await tester.pumpWidget(
      AppStartup(
        initialize: () async {
          final config = await SupabaseConfig.load();
          config.validate();
        },
        child: _readyApp,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ready'), findsOneWidget);
    expect(find.text('Aplikasi tidak dapat dimulakan'), findsNothing);
  });

  testWidgets('repeated failed retries never escape as unhandled errors', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      AppStartup(
        initialize: () async {
          attempts++;
          throw StateError('Still unavailable');
        },
        child: _readyApp,
      ),
    );
    await tester.pumpAndSettle();
    for (var retry = 0; retry < 3; retry++) {
      await tester.tap(find.byKey(const Key('app-startup-retry')));
      // Real devices may deliver the error before rebuilding FutureBuilder.
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(find.text('Aplikasi tidak dapat dimulakan'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    expect(attempts, 4);
  });

  testWidgets('renders a first frame while initialization is pending', (
    tester,
  ) async {
    final completion = Completer<void>();
    await tester.pumpWidget(
      AppStartup(initialize: () => completion.future, child: _readyApp),
    );
    expect(find.text('Menyediakan aplikasi...'), findsOneWidget);
    expect(find.text('Ready'), findsNothing);
    completion.complete();
    await tester.pumpAndSettle();
    expect(find.text('Ready'), findsOneWidget);
    expect(find.text('Menyediakan aplikasi...'), findsNothing);
  });

  testWidgets('missing publishable key displays a recoverable startup error', (
    tester,
  ) async {
    await tester.pumpWidget(
      AppStartup(
        initialize: () async {
          const SupabaseConfig(
            url: 'https://example.supabase.co',
            publishableKey: '',
          ).validate();
        },
        child: _readyApp,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Aplikasi tidak dapat dimulakan'), findsOneWidget);
    expect(find.text('Cuba Semula'), findsOneWidget);
    expect(find.text('Ready'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('retry initializes again and opens the app after success', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      AppStartup(
        initialize: () async {
          attempts++;
          if (attempts == 1) {
            throw StateError('Temporary initialization failure');
          }
        },
        child: _readyApp,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('app-startup-retry')));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.text('Ready'), findsOneWidget);
    expect(find.text('Aplikasi tidak dapat dimulakan'), findsNothing);
  });
}
