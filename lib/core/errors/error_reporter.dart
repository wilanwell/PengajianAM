import 'dart:developer' as developer;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// Destination for errors that the app recovers from or cannot handle.
///
/// The default [LogErrorReporter] writes to the platform log. To send errors
/// to a crash-reporting service (for example Sentry or Firebase Crashlytics),
/// implement this interface and pass it to [AppErrorReporting.install].
abstract interface class ErrorReporter {
  void report(
    Object error,
    StackTrace? stackTrace, {
    String? context,
    bool fatal = false,
  });
}

/// Writes errors to the platform log (visible in `flutter logs` / logcat).
class LogErrorReporter implements ErrorReporter {
  const LogErrorReporter();

  @override
  void report(
    Object error,
    StackTrace? stackTrace, {
    String? context,
    bool fatal = false,
  }) {
    developer.log(
      context ?? (fatal ? 'Unhandled error' : 'Handled error'),
      name: 'PengajianAm',
      error: error,
      stackTrace: stackTrace,
      level: fatal ? 1000 : 900,
    );
  }
}

/// Global error reporting for the app.
abstract final class AppErrorReporting {
  static ErrorReporter _reporter = const LogErrorReporter();

  static ErrorReporter get reporter => _reporter;

  /// Routes uncaught framework and platform errors to [reporter].
  ///
  /// Call once in `main()` after `WidgetsFlutterBinding.ensureInitialized()`.
  static void install([ErrorReporter reporter = const LogErrorReporter()]) {
    _reporter = reporter;

    final previousFlutterHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      _reporter.report(
        details.exception,
        details.stack,
        context: details.context?.toDescription() ?? details.library,
        fatal: !details.silent,
      );
      previousFlutterHandler?.call(details);
    };

    ui.PlatformDispatcher.instance.onError = (error, stackTrace) {
      _reporter.report(error, stackTrace, fatal: true);
      // Handled: keeps the app running instead of terminating the isolate.
      return true;
    };
  }

  /// Replaces the reporter, e.g. with a fake in tests.
  @visibleForTesting
  static set reporter(ErrorReporter value) => _reporter = value;
}

/// Records an error the app recovered from (for example after showing a
/// friendly message), so failures are still visible to the developer.
void reportError(Object error, StackTrace? stackTrace, {String? context}) {
  AppErrorReporting.reporter.report(error, stackTrace, context: context);
}
