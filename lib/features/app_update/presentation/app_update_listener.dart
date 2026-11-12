import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import 'app_update_controller.dart';

/// Checks for app updates at start and when the app returns to the
/// foreground (at most every [recheckInterval]).
///
/// * Server minimum not met: a blocking "Kemas kini diperlukan" screen.
/// * Newer version on Google Play: a prompt that downloads in the background,
///   then offers "Mulakan semula" to install.
class AppUpdateListener extends ConsumerStatefulWidget {
  const AppUpdateListener({
    required this.scaffoldMessengerKey,
    required this.child,
    this.recheckInterval = const Duration(hours: 6),
    super.key,
  });

  final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey;
  final Widget child;
  final Duration recheckInterval;

  @override
  ConsumerState<AppUpdateListener> createState() => _AppUpdateListenerState();
}

class _AppUpdateListenerState extends ConsumerState<AppUpdateListener>
    with WidgetsBindingObserver {
  DateTime? _lastCheck;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final last = _lastCheck;
    final required =
        ref.read(appUpdateControllerProvider).status ==
        AppUpdateStatus.required;
    // A blocked learner may have just updated in Play: recheck right away.
    if (required ||
        last == null ||
        DateTime.now().difference(last) >= widget.recheckInterval) {
      _check();
    }
  }

  void _check() {
    if (!mounted) return;
    _lastCheck = DateTime.now();
    unawaited(ref.read(appUpdateControllerProvider.notifier).check());
  }

  void _show(SnackBar snackBar) {
    widget.scaffoldMessengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AppUpdateState>(appUpdateControllerProvider, (previous, next) {
      if (previous?.status == next.status) return;
      final controller = ref.read(appUpdateControllerProvider.notifier);
      switch (next.status) {
        case AppUpdateStatus.available:
          _show(
            SnackBar(
              key: const Key('app-update-available'),
              content: const Text('Versi baharu aplikasi tersedia.'),
              duration: const Duration(seconds: 10),
              action: SnackBarAction(
                label: 'Kemas kini',
                onPressed: () => unawaited(controller.startUpdate()),
              ),
            ),
          );
        case AppUpdateStatus.readyToInstall:
          _show(
            SnackBar(
              key: const Key('app-update-ready'),
              content: const Text(
                'Kemas kini sedia dipasang. Aplikasi akan dimulakan semula.',
              ),
              duration: const Duration(days: 1),
              action: SnackBarAction(
                label: 'Mulakan semula',
                onPressed: () => unawaited(controller.install()),
              ),
            ),
          );
        case AppUpdateStatus.idle:
        case AppUpdateStatus.required:
        case AppUpdateStatus.downloading:
          break;
      }
    });

    final state = ref.watch(appUpdateControllerProvider);
    return Stack(
      children: [
        widget.child,
        if (state.status == AppUpdateStatus.required)
          Positioned.fill(
            child: _RequiredUpdateView(
              message: state.message,
              onUpdate: () => unawaited(
                ref.read(appUpdateControllerProvider.notifier).updateNow(),
              ),
            ),
          ),
      ],
    );
  }
}

class _RequiredUpdateView extends StatelessWidget {
  const _RequiredUpdateView({required this.message, required this.onUpdate});

  final String? message;
  final VoidCallback onUpdate;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      key: const Key('app-update-required'),
      color: AppColors.background,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.system_update_rounded,
                    size: 56,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Kemas kini diperlukan',
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    message ??
                        'Versi aplikasi ini tidak lagi disokong. Kemas kini '
                            'melalui Google Play untuk terus belajar. Kemajuan '
                            'anda kekal selamat.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyLarge,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton.icon(
                    key: const Key('app-update-required-button'),
                    onPressed: onUpdate,
                    icon: const Icon(Icons.shop_rounded),
                    label: const Text('Kemas kini sekarang'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
