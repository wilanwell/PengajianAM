import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/app/theme/app_theme.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/data/services/email_confirmation_resender.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/entities/auth_registration_result.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/entities/auth_session.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/exceptions/authentication_failure.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/repositories/auth_session_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/presentation/controllers/auth_session_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/presentation/pages/login_page.dart';

class _UnconfirmedAuth implements AuthSessionRepository {
  @override
  AuthSession? get currentSession => null;
  @override
  Stream<AuthSession?> get authStateChanges => const Stream.empty();
  @override
  Future<AuthSession> signInWithPassword({
    required String email,
    required String password,
  }) async => throw const EmailNotConfirmedFailure();
  @override
  Future<AuthRegistrationResult> signUp({
    required String displayName,
    required String email,
    required String password,
  }) => throw UnimplementedError();
  @override
  Future<void> sendPasswordResetEmail({required String email}) async {}
  @override
  Future<void> updatePassword({required String newPassword}) async {}
  @override
  Future<void> signOut() async {}
}

const _expiredNotice =
    'Pautan tamat tempoh atau tidak sah. Jika belum disahkan, tekan "Tidak '
    'terima e-mel pengesahan?" di bawah.';

class _Resender implements EmailConfirmationResender {
  _Resender({this.fail = false});
  final bool fail;
  @override
  Future<void> resend({required String email}) async {
    if (fail) throw const AuthenticationFailure('Sila tunggu sebentar.');
  }
}

Future<void> _open(
  WidgetTester tester,
  Size size, {
  bool fail = false,
  String? notice,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPadding);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        emailConfirmationResenderProvider.overrideWithValue(
          _Resender(fail: fail),
        ),
        authSessionRepositoryProvider.overrideWithValue(_UnconfirmedAuth()),
      ],
      child: RepaintBoundary(
        key: const Key('login-preview'),
        child: MaterialApp(
          theme: AppTheme.light,
          home: LoginPage(notice: notice),
        ),
      ),
    ),
  );
  await tester.runAsync(
    () => precacheImage(
      const AssetImage('assets/branding/app_logo_full.png'),
      tester.element(find.byType(LoginPage)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    final sdk = Platform.environment['FLUTTER_ROOT']!;
    for (final family in ['Roboto', 'Ahem']) {
      final font = FontLoader(family)
        ..addFont(
          File(
            '$sdk/bin/cache/artifacts/material_fonts/roboto-regular.ttf',
          ).readAsBytes().then(ByteData.sublistView),
        );
      await font.load();
    }
    final icons = FontLoader('MaterialIcons')
      ..addFont(
        File(
          '$sdk/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
        ).readAsBytes().then(ByteData.sublistView),
      );
    await icons.load();
  });
  void expectFitsOnOneScreen(WidgetTester tester, Size size) {
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(scroll.position.maxScrollExtent, 0);
    expect(
      tester.getBottomRight(find.text('Dasar Privasi')).dy,
      lessThanOrEqualTo(size.height - 24),
    );
    expect(tester.takeException(), isNull);
  }

  for (final size in [const Size(360, 640), const Size(360, 740)]) {
    testWidgets('an expired-link notice still fits on one screen at $size', (
      tester,
    ) async {
      await _open(tester, size, notice: _expiredNotice);
      expectFitsOnOneScreen(tester, size);
      await _preview(tester, 'login-notice-${size.height.toInt()}');
    });

    testWidgets('an unconfirmed sign-in error still fits at $size', (
      tester,
    ) async {
      await _open(tester, size);
      await tester.enterText(
        find.byType(TextFormField).first,
        'aina@example.com',
      );
      await tester.enterText(find.byType(TextFormField).last, 'rahsia123');
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('login-resend-confirmation')),
        findsOneWidget,
      );
      expectFitsOnOneScreen(tester, size);
      await _preview(tester, 'login-error-${size.height.toInt()}');
    });
  }

  for (final size in [
    const Size(360, 640),
    const Size(360, 740),
    const Size(393, 852),
    const Size(412, 915),
  ]) {
    testWidgets('all login content fits without scrolling at $size', (
      tester,
    ) async {
      await _open(tester, size);
      final scroll = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(scroll.position.maxScrollExtent, 0);
      expect(
        tester.getBottomRight(find.text('Dasar Privasi')).dy,
        lessThanOrEqualTo(size.height),
      );
      final confirmation = tester.getRect(
        find.text('Tidak terima e-mel pengesahan?'),
      );
      final forgot = tester.getRect(find.text('Lupa kata laluan?'));
      expect(forgot.top - confirmation.bottom, lessThanOrEqualTo(12));
      final loginButton = tester.getRect(find.byType(FilledButton));
      expect(loginButton.top - forgot.bottom, greaterThanOrEqualTo(16));
      expect(tester.takeException(), isNull);
      await _preview(tester, 'login-${size.width.toInt()}');
    });
  }

  for (final fail in [false, true]) {
    testWidgets(
      'resend ${fail ? 'failure' : 'success'} appears only in a dismissible dialog',
      (tester) async {
        await _open(tester, const Size(393, 852), fail: fail);
        await tester.enterText(
          find.byType(TextFormField).first,
          'aina@example.com',
        );
        await tester.tap(find.byKey(const Key('login-request-confirmation')));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        final message = fail
            ? find.text('Sila tunggu sebentar.')
            : find.textContaining('Jika akaun aina@example.com');
        expect(
          find.descendant(of: find.byType(AlertDialog), matching: message),
          findsOneWidget,
        );
        if (!fail) await _preview(tester, 'login-confirmation-dialog');
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(message, findsNothing);
        expect(find.text('aina@example.com'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('invalid email feedback can be opened again after dismissing', (
    tester,
  ) async {
    await _open(tester, const Size(393, 852));
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const Key('login-request-confirmation')));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets(
    'short viewport with keyboard still allows reaching all content',
    (tester) async {
      await _open(tester, const Size(360, 740));
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Dasar Privasi'));
      await tester.pumpAndSettle();
      expect(
        tester.getBottomRight(find.text('Dasar Privasi')).dy,
        lessThanOrEqualTo(440),
      );
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _preview(WidgetTester tester, String name) async {
  final directory = Platform.environment['LOGIN_PREVIEW_DIR'];
  if (directory == null) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('login-preview')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(
      '$directory/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
