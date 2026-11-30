import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/core/config/auth_callback_links.dart';

void main() {
  test('native confirmation uses Cloudflare and accepts legacy emails', () {
    expect(
      AuthCallbackLinks.confirmationUrl,
      'https://pengajianam-stpm.pages.dev/email-confirmed',
    );
    for (final host in [AuthCallbackLinks.host, AuthCallbackLinks.legacyHost]) {
      expect(
        AuthCallbackLinks.accepts(
          Uri.parse('https://$host/email-confirmed?code=test'),
        ),
        isTrue,
      );
      for (final bad in [
        'https://$host.evil.example/email-confirmed',
        'http://$host/email-confirmed',
        'https://$host:444/email-confirmed',
        'https://user@$host/email-confirmed',
        'https://$host/other',
      ]) {
        expect(AuthCallbackLinks.accepts(Uri.parse(bad)), isFalse, reason: bad);
      }
    }
  });
  final origin = Uri.parse('http://localhost:8787');

  test('web redirects preserve origin and distinguish recovery', () {
    expect(
      AuthCallbackLinks.webCallback(origin, recovery: false).toString(),
      'http://localhost:8787/auth/callback?flow=confirmation',
    );
    final recovery = AuthCallbackLinks.webCallback(origin, recovery: true);
    expect(
      recovery.toString(),
      'http://localhost:8787/auth/callback?flow=recovery',
    );
    expect(AuthCallbackLinks.isRecovery(recovery, webOrigin: origin), isTrue);
  });

  test('web accepts only its exact origin and callback path', () {
    final valid = Uri.parse(
      'http://localhost:8787/auth/callback?flow=confirmation&code=test-only',
    );
    expect(AuthCallbackLinks.accepts(valid, webOrigin: origin), isTrue);
    for (final invalid in [
      'https://evil.example/auth/callback?code=test-only',
      'http://localhost:8788/auth/callback?code=test-only',
      'http://user@localhost:8787/auth/callback?code=test-only',
      'http://localhost:8787/other?code=test-only',
      'http://localhost:8787/auth/callback/?code=test-only',
      AuthCallbackLinks.confirmationUrl,
      'com.welljoel.pengajianam://reset-password/?code=test-only',
    ]) {
      expect(
        AuthCallbackLinks.accepts(Uri.parse(invalid), webOrigin: origin),
        isFalse,
        reason: invalid,
      );
    }
  });

  test('production callbacks require HTTPS but loopback allows HTTP', () {
    expect(
      () => AuthCallbackLinks.webCallback(
        Uri.parse('http://example.com'),
        recovery: false,
      ),
      throwsArgumentError,
    );
    expect(
      AuthCallbackLinks.webCallback(
        Uri.parse('https://learn.example.com'),
        recovery: false,
      ).host,
      'learn.example.com',
    );
  });
}
