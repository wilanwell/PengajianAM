import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/errors/error_reporter.dart';
import '../../../core/services/supabase_client_provider.dart';
import '../data/app_release_policy_repository.dart';
import '../data/play_update_gateway.dart';

final androidUpdatesEnabledProvider = Provider<bool>(
  (ref) => !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
);

final appReleasePolicyRepositoryProvider = Provider<AppReleasePolicyRepository>(
  (ref) => SupabaseAppReleasePolicyRepository(ref.read(supabaseClientProvider)),
);

final playUpdateGatewayProvider = Provider<PlayUpdateGateway>(
  (ref) => const GooglePlayUpdateGateway(),
);

/// Installed build number (versionCode); 0 when unknown.
final currentAppBuildProvider = Provider<Future<int> Function()>(
  (ref) => () async {
    final info = await PackageInfo.fromPlatform();
    return int.tryParse(info.buildNumber) ?? 0;
  },
);

enum AppUpdateStatus {
  /// Up to date, unknown, or the learner chose "Nanti".
  idle,

  /// This build is below the server minimum: the app is blocked.
  required,

  /// Google Play has a newer version that can download in the background.
  available,
  downloading,

  /// Downloaded; restarting installs it.
  readyToInstall,
}

class AppUpdateState {
  const AppUpdateState({this.status = AppUpdateStatus.idle, this.message});
  final AppUpdateStatus status;
  final String? message;
}

final appUpdateControllerProvider =
    NotifierProvider<AppUpdateController, AppUpdateState>(
      AppUpdateController.new,
    );

class AppUpdateController extends Notifier<AppUpdateState> {
  bool _checking = false;

  @override
  AppUpdateState build() => const AppUpdateState();

  /// Checks the server minimum first, then Google Play. Any failure leaves the
  /// app usable: an update check must never lock learners out by mistake.
  Future<void> check() async {
    if (!ref.read(androidUpdatesEnabledProvider) ||
        _checking ||
        state.status == AppUpdateStatus.downloading ||
        state.status == AppUpdateStatus.readyToInstall) {
      return;
    }
    _checking = true;
    try {
      final build = await ref.read(currentAppBuildProvider)();
      final policy = await ref.read(appReleasePolicyRepositoryProvider).load();
      if (policy != null && policy.requiresUpdate(build)) {
        state = AppUpdateState(
          status: AppUpdateStatus.required,
          message: policy.message,
        );
        return;
      }
      if (state.status == AppUpdateStatus.required) {
        state = const AppUpdateState();
      }
      final offer = await ref.read(playUpdateGatewayProvider).checkForUpdate();
      if (offer == PlayUpdateOffer.flexible &&
          state.status == AppUpdateStatus.idle) {
        state = const AppUpdateState(status: AppUpdateStatus.available);
      }
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
    } finally {
      _checking = false;
    }
  }

  /// "Kemas kini" on the flexible prompt: download in the background.
  Future<void> startUpdate() async {
    if (!ref.read(androidUpdatesEnabledProvider)) return;
    if (state.status != AppUpdateStatus.available) return;
    state = const AppUpdateState(status: AppUpdateStatus.downloading);
    final downloaded = await ref
        .read(playUpdateGatewayProvider)
        .startFlexibleUpdate();
    state = AppUpdateState(
      status: downloaded
          ? AppUpdateStatus.readyToInstall
          : AppUpdateStatus.idle,
    );
  }

  /// "Mulakan semula": install the downloaded update.
  Future<void> install() async {
    if (!ref.read(androidUpdatesEnabledProvider)) return;
    if (state.status != AppUpdateStatus.readyToInstall) return;
    try {
      await ref.read(playUpdateGatewayProvider).completeFlexibleUpdate();
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
    }
  }

  /// Button on the required-update screen.
  Future<void> updateNow() async {
    if (!ref.read(androidUpdatesEnabledProvider)) return;
    final gateway = ref.read(playUpdateGatewayProvider);
    if (!await gateway.performImmediateUpdate()) {
      await gateway.openStorePage();
    }
  }

  /// "Nanti" on the flexible prompt.
  void dismiss() {
    if (state.status == AppUpdateStatus.available) {
      state = const AppUpdateState();
    }
  }
}
