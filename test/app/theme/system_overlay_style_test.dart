import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/app/theme/app_theme.dart';

void main() {
  group('edge-to-edge system bars', () {
    // Android 15+ ignores bar colours and Play flags the deprecated APIs that
    // set them, so every style must keep both bars transparent.
    for (final (name, style) in [
      ('on primary', AppTheme.overlayOnPrimary),
      ('on light', AppTheme.overlayOnLight),
    ]) {
      test('$name keeps both system bars transparent', () {
        expect(style.statusBarColor, Colors.transparent);
        expect(style.systemNavigationBarColor, Colors.transparent);
        expect(style.systemNavigationBarDividerColor, Colors.transparent);
        expect(style.systemNavigationBarIconBrightness, Brightness.dark);
      });
    }

    test('status icons contrast with what is drawn behind them', () {
      expect(
        AppTheme.overlayOnPrimary.statusBarIconBrightness,
        Brightness.light,
      );
      expect(AppTheme.overlayOnLight.statusBarIconBrightness, Brightness.dark);
    });

    test('app bars use the style for the primary colour', () {
      expect(
        AppTheme.light.appBarTheme.systemOverlayStyle,
        AppTheme.overlayOnPrimary,
      );
    });
  });
}
