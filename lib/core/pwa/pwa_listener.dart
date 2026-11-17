import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_colors.dart';
import 'pwa_status.dart';

/// Browser-only shell. Native layouts and Play updates retain their own flow.
class PwaListener extends ConsumerWidget {
  const PwaListener({required this.child, this.navigatorKey, super.key});
  final Widget child;
  final GlobalKey<NavigatorState>? navigatorKey;

  BuildContext _dialogContext(BuildContext context) =>
      navigatorKey?.currentState?.overlay?.context ?? context;

  Future<void> _confirmUpdate(BuildContext context, PwaActions actions) async {
    final confirmed = await showDialog<bool>(
      context: _dialogContext(context),
      builder: (context) => AlertDialog(
        title: const Text('Muat semula aplikasi?'),
        content: const Text(
          'Pastikan latihan anda sudah disimpan sebelum meneruskan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Muat semula'),
          ),
        ],
      ),
    );
    if (confirmed == true) await actions.update();
  }

  void _installHelp(BuildContext context) {
    showDialog<void>(
      context: _dialogContext(context),
      builder: (context) => AlertDialog(
        title: const Text('Pasang pada peranti'),
        content: const Text(
          'Android atau komputer: buka menu browser dan pilih Pasang aplikasi.\n\n'
          'iPhone atau iPad: pilih Kongsi, kemudian Tambah ke Skrin Utama.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Faham'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(pwaEnabledProvider)) return child;
    final status =
        ref.watch(pwaStatusProvider).value ??
        const PwaStatus(preparing: true, tabActive: false);
    final actions = ref.watch(pwaActionsProvider);
    if (!status.tabActive && !status.tabBlocked) {
      // Wait for the browser's tab lock on the same blue startup background.
      return const ColoredBox(color: AppColors.primary);
    }
    if (!status.tabActive) {
      return Material(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    status.tabBlocked ? Icons.tab : Icons.hourglass_empty,
                    size: 40,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    status.tabBlocked
                        ? 'Aplikasi sedang dibuka di tab lain'
                        : 'Menyediakan aplikasi…',
                    textAlign: TextAlign.center,
                  ),
                  if (status.tabBlocked) ...[
                    const SizedBox(height: 12),
                    Text(
                      status.error ??
                          'Tutup tab aplikasi yang lain, kemudian cuba semula di sini.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: actions.retry,
                      child: const Text('Cuba semula'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }
    final label =
        status.error ??
        (status.ready
            ? 'Latihan tetamu sedia offline'
            : status.preparing
            ? 'Menyediakan latihan offline…'
            : 'Latihan offline belum tersedia');
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Column(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                key: const Key('pwa-content'),
                constraints: const BoxConstraints(maxWidth: 1100),
                child: child,
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        status.error != null
                            ? Icons.info_outline
                            : status.ready
                            ? Icons.offline_pin_outlined
                            : Icons.cloud_download_outlined,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          label,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                  if (status.error != null ||
                      (!status.ready && !status.preparing))
                    TextButton(
                      onPressed: actions.retry,
                      child: const Text('Cuba semula'),
                    ),
                  if (status.updateAvailable)
                    TextButton(
                      onPressed: () => _confirmUpdate(context, actions),
                      child: const Text('Kemas kini'),
                    ),
                  if (!status.installed)
                    if (status.canInstall)
                      TextButton(
                        onPressed: actions.install,
                        child: const Text('Pasang'),
                      )
                    else
                      TextButton.icon(
                        onPressed: () => _installHelp(context),
                        icon: const Icon(Icons.install_mobile, size: 20),
                        label: const Text('Cara memasang'),
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
