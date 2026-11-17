import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/errors/error_reporter.dart';
import 'theme/app_colors.dart';
import 'theme/app_spacing.dart';
import 'theme/app_theme.dart';

/// Paints a Flutter screen before initializing services, including on failure.
class AppStartup extends StatefulWidget {
  const AppStartup({required this.initialize, required this.child, super.key});

  final Future<void> Function() initialize;
  final Widget child;

  @override
  State<AppStartup> createState() => _AppStartupState();
}

class _AppStartupState extends State<AppStartup> {
  late Future<void> _initialization;

  @override
  void initState() {
    super.initState();
    _initialization = _startInitialization();
  }

  Future<void> _startInitialization() {
    final attempt = _initialize();
    // Retry can fail before the next frame subscribes via FutureBuilder.
    // Handle that interval too; FutureBuilder still receives the same error.
    attempt.ignore();
    return attempt;
  }

  Future<void> _initialize() async {
    try {
      await widget.initialize();
    } catch (error, stackTrace) {
      reportError(
        error,
        stackTrace,
        context: 'Application initialization failed',
      );
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initialization,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            !snapshot.hasError) {
          return widget.child;
        }

        // Keep the web shell's blue background until the existing SplashPage
        // can render. A separate loading screen would show a second splash.
        if (kIsWeb && !snapshot.hasError) {
          return const ColoredBox(color: AppColors.primary);
        }

        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Pengajian AM STPM Objektif',
          theme: AppTheme.light,
          home: AnnotatedRegion<SystemUiOverlayStyle>(
            value: AppTheme.overlayOnLight,
            child: Scaffold(
              body: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: AppSpacing.screenPadding,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (snapshot.hasError) ...[
                            const Icon(
                              Icons.error_outline_rounded,
                              color: AppColors.error,
                              size: 48,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            const Text(
                              'Aplikasi tidak dapat dimulakan',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            const Text(
                              'Sila cuba semula. Jika masalah berterusan, '
                              'kemas kini aplikasi atau hubungi sokongan.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            FilledButton(
                              key: const Key('app-startup-retry'),
                              onPressed: () => setState(() {
                                _initialization = _startInitialization();
                              }),
                              child: const Text('Cuba Semula'),
                            ),
                          ] else ...[
                            const CircularProgressIndicator(),
                            const SizedBox(height: AppSpacing.md),
                            const Text('Menyediakan aplikasi...'),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
