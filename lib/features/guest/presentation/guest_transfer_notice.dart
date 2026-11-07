import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/session/app_authenticated_session_controller.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/app_spacing.dart';
import '../../authentication/presentation/controllers/auth_session_controller.dart';
import 'guest_providers.dart';

/// Account recovery belongs with the account, not above every learning screen.
class GuestTransferNotice extends ConsumerWidget {
  const GuestTransferNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final warning = ref.watch(guestTransferProvider);
    if (warning == null || ref.watch(guestModeProvider)) {
      return const SizedBox.shrink();
    }
    final authenticated = ref
        .watch(authSessionControllerProvider)
        .isAuthenticated;
    if (!authenticated) {
      return const SizedBox.shrink();
    }
    final busy = ref.watch(appAuthenticatedSessionControllerProvider);
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Semantics(
        liveRegion: true,
        child: Container(
          key: const Key('guest-transfer-notice'),
          padding: AppSpacing.cardPadding,
          decoration: BoxDecoration(
            color: AppColors.warningBackground,
            borderRadius: AppRadius.large,
            border: Border.all(color: AppColors.warning.withAlpha(70)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.sync_problem_rounded,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Pemindahan kemajuan',
                      style: textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(warning, style: textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.xs),
              TextButton.icon(
                onPressed: busy
                    ? null
                    : () async {
                        await ref
                            .read(
                              appAuthenticatedSessionControllerProvider
                                  .notifier,
                            )
                            .prepareAuthenticatedSession();
                      },
                icon: const Icon(Icons.refresh_rounded),
                label: Text(busy ? 'Sedang memindahkan…' : 'Cuba semula'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
