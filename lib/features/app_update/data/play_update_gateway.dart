import 'package:flutter/foundation.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/errors/error_reporter.dart';

/// What Google Play reports about a newer version.
enum PlayUpdateOffer { none, flexible, immediateOnly }

/// Thin wrapper over the Play In-App Updates API and the store link, so the
/// update flow can be tested without Google Play.
abstract interface class PlayUpdateGateway {
  /// Never throws; [PlayUpdateOffer.none] when Play is unavailable (debug
  /// builds, sideloaded installs, offline).
  Future<PlayUpdateOffer> checkForUpdate();

  /// Downloads in the background. True when the download finished.
  Future<bool> startFlexibleUpdate();

  /// Restarts the app into the downloaded version.
  Future<void> completeFlexibleUpdate();

  /// Full-screen Play update. True when Play took over the update.
  Future<bool> performImmediateUpdate();

  /// Opens the app's Google Play page.
  Future<void> openStorePage();
}

class GooglePlayUpdateGateway implements PlayUpdateGateway {
  const GooglePlayUpdateGateway();

  static final Uri storePage = Uri.parse(
    'https://play.google.com/store/apps/details?id=com.welljoel.pengajian_am_stpm_objektif',
  );

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<PlayUpdateOffer> checkForUpdate() async {
    if (!_supported) return PlayUpdateOffer.none;
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability != UpdateAvailability.updateAvailable) {
        return PlayUpdateOffer.none;
      }
      if (info.flexibleUpdateAllowed) return PlayUpdateOffer.flexible;
      if (info.immediateUpdateAllowed) return PlayUpdateOffer.immediateOnly;
      return PlayUpdateOffer.none;
    } catch (error, stackTrace) {
      // Expected outside Google Play installs (debug, sideload, emulator).
      reportError(error, stackTrace);
      return PlayUpdateOffer.none;
    }
  }

  @override
  Future<bool> startFlexibleUpdate() async {
    try {
      return await InAppUpdate.startFlexibleUpdate() == AppUpdateResult.success;
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      return false;
    }
  }

  @override
  Future<void> completeFlexibleUpdate() => InAppUpdate.completeFlexibleUpdate();

  @override
  Future<bool> performImmediateUpdate() async {
    if (!_supported) return false;
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability != UpdateAvailability.updateAvailable ||
          !info.immediateUpdateAllowed) {
        return false;
      }
      return await InAppUpdate.performImmediateUpdate() ==
          AppUpdateResult.success;
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      return false;
    }
  }

  @override
  Future<void> openStorePage() async {
    try {
      await launchUrl(storePage, mode: LaunchMode.externalApplication);
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
    }
  }
}
