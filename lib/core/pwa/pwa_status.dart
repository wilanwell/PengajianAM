import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/browser_bridge.dart';

class PwaStatus {
  const PwaStatus({
    this.ready = false,
    this.preparing = false,
    this.updateAvailable = false,
    this.canInstall = false,
    this.installed = false,
    this.tabActive = true,
    this.tabBlocked = false,
    this.error,
  });
  final bool ready;
  final bool preparing;
  final bool updateAvailable;
  final bool canInstall;
  final bool installed;
  final bool tabActive;
  final bool tabBlocked;
  final String? error;

  factory PwaStatus.fromJson(String raw) {
    final data = jsonDecode(raw) as Map<String, dynamic>;
    return PwaStatus(
      ready: data['ready'] == true,
      preparing: data['preparing'] == true,
      updateAvailable: data['updateAvailable'] == true,
      canInstall: data['canInstall'] == true,
      installed: data['installed'] == true,
      tabActive: data['tabActive'] == true,
      tabBlocked: data['tabBlocked'] == true,
      error: data['error'] is String ? data['error'] as String : null,
    );
  }
}

final pwaEnabledProvider = Provider<bool>((ref) => kIsWeb);
final pwaStatusProvider = StreamProvider<PwaStatus>((ref) {
  return browserPwaStates.map(PwaStatus.fromJson);
});

class PwaActions {
  const PwaActions({
    this.install = installPwa,
    this.update = updatePwa,
    this.retry = retryPwa,
  });
  final Future<void> Function() install;
  final Future<void> Function() update;
  final Future<void> Function() retry;
}

final pwaActionsProvider = Provider<PwaActions>((ref) => const PwaActions());
