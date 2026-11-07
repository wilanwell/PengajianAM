import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/core/errors/error_reporter.dart';

class _RecordingReporter implements ErrorReporter {
  final reports = <(Object, bool, String?)>[];

  @override
  void report(
    Object error,
    StackTrace? stackTrace, {
    String? context,
    bool fatal = false,
  }) {
    reports.add((error, fatal, context));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('reportError sends handled errors to the active reporter', () {
    final recorder = _RecordingReporter();
    final previous = AppErrorReporting.reporter;
    AppErrorReporting.reporter = recorder;
    addTearDown(() => AppErrorReporting.reporter = previous);

    reportError(StateError('offline'), StackTrace.current, context: 'Home');

    expect(recorder.reports, hasLength(1));
    expect(recorder.reports.single.$1, isA<StateError>());
    expect(recorder.reports.single.$2, isFalse);
    expect(recorder.reports.single.$3, 'Home');
  });

  test('install routes uncaught framework errors as fatal', () {
    final recorder = _RecordingReporter();
    final previousReporter = AppErrorReporting.reporter;
    final previousFlutter = FlutterError.onError;
    final dispatcher = ui.PlatformDispatcher.instance;
    final previousPlatform = dispatcher.onError;
    addTearDown(() {
      AppErrorReporting.reporter = previousReporter;
      FlutterError.onError = previousFlutter;
      dispatcher.onError = previousPlatform;
    });

    // Keep the test framework's handler out of the chain for this check.
    FlutterError.onError = null;
    AppErrorReporting.install(recorder);
    FlutterError.onError!(
      FlutterErrorDetails(exception: Exception('layout'), library: 'widgets'),
    );
    final handled = dispatcher.onError!(Exception('async'), StackTrace.empty);

    expect(recorder.reports.map((r) => r.$2), [true, true]);
    expect(handled, isTrue);
  });
}
