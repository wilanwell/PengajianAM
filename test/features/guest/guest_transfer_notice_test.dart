import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/app/theme/app_theme.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/entities/auth_session.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/repositories/auth_session_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/presentation/controllers/auth_session_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/data/guest_learning_store.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/presentation/guest_providers.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/presentation/guest_transfer_notice.dart';
import 'package:pengajian_am_stpm_objektif/features/profile/presentation/widgets/profile_error_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Auth extends Fake implements AuthSessionRepository {
  @override
  AuthSession get currentSession => AuthSession(
    isAuthenticated: true,
    userId: 'account-a',
    signedInAt: DateTime(2026),
  );
  @override
  Stream<AuthSession?> get authStateChanges => const Stream.empty();
}

class _Gateway implements GuestImportGateway {
  bool fail = true;
  Completer<void>? hold;
  final ids = <String>{};
  int calls = 0;
  @override
  String get currentUserId => 'account-a';
  @override
  Future<Object?> importAttempts(String userId, List<dynamic> attempts) async {
    calls++;
    ids.addAll(attempts.map((a) => a['id'] as String));
    if (fail) throw StateError('Connection lost after commit');
    await hold?.future;
    return {'acceptedCount': attempts.length};
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'profile retry retains journal, prevents double taps and clears on success even with profile error',
    (tester) async {
      final store = GuestLearningStore();
      final gateway = _Gateway();
      final container = ProviderContainer(
        overrides: [
          guestLearningStoreProvider.overrideWithValue(store),
          guestImportGatewayProvider.overrideWithValue(gateway),
          authSessionRepositoryProvider.overrideWithValue(_Auth()),
        ],
      );
      addTearDown(container.dispose);
      await (() async {
        await store.setActive(true);
        await store.access(
          (d) => d['attempts'] = [
            {'id': 'quiz-a'},
          ],
          save: true,
        );
        await store.bindToAccount('account-a');
        await container
            .read(authSessionControllerProvider.notifier)
            .loadSession();
        await container
            .read(guestTransferProvider.notifier)
            .transfer('account-a');
      })();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: ProfileErrorView(
                message: 'Profil tidak dapat dimuatkan.',
                onRetry: () {},
                notice: const GuestTransferNotice(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pemindahan kemajuan'), findsOneWidget);
      expect(await store.pendingTransfer('account-a'), isNotNull);
      gateway
        ..fail = false
        ..hold = Completer<void>();
      await tester.tap(find.text('Cuba semula'));
      await tester.pump();
      expect(
        tester
            .widget<TextButton>(
              find.widgetWithText(TextButton, 'Sedang memindahkan…'),
            )
            .onPressed,
        isNull,
      );
      gateway.hold!.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('guest-transfer-notice')), findsNothing);
      expect(await store.pendingTransfer('account-a'), isNull);
      expect(gateway.calls, 2);
      expect(gateway.ids, {'quiz-a'});
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'ordinary profile needs no auth or import work when no transfer is pending',
    (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: Scaffold(body: GuestTransferNotice())),
        ),
      );
      expect(find.byKey(const Key('guest-transfer-notice')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
