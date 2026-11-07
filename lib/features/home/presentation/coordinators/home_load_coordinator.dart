import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../controllers/home_controller.dart';
import '../controllers/home_state.dart';

typedef HomeLoadAction = Future<void> Function(bool forceRefresh);

typedef HomeStatusReader = HomeStatus Function();

final homeLoadCoordinatorProvider = Provider<HomeLoadCoordinator>((ref) {
  return HomeLoadCoordinator(
    loadDashboardAction: (forceRefresh) {
      final controller = ref.read(homeControllerProvider.notifier);

      if (forceRefresh) {
        return controller.refreshDashboard();
      }

      return controller.loadDashboard();
    },
    readHomeStatus: () {
      return ref.read(homeControllerProvider).status;
    },
  );
});

class HomeLoadCoordinator {
  const HomeLoadCoordinator({
    required this.loadDashboardAction,
    required this.readHomeStatus,
  });

  final HomeLoadAction loadDashboardAction;

  final HomeStatusReader readHomeStatus;

  Future<void> loadInitial() {
    return loadDashboardAction(true);
  }

  Future<void> refreshDashboard() {
    return loadDashboardAction(true);
  }

  Future<void> retryDashboard() {
    return loadDashboardAction(true);
  }

  Future<void> synchronizeAfterProgressChange({
    required bool isLoggingOut,
  }) async {
    if (isLoggingOut) {
      return;
    }

    if (readHomeStatus() == HomeStatus.loading) {
      return;
    }

    await loadDashboardAction(true);
  }

  Future<void> ensureLoadedAfterInvalidation({
    required bool isLoggingOut,
  }) async {
    if (isLoggingOut) {
      return;
    }

    if (readHomeStatus() != HomeStatus.initial) {
      return;
    }

    await loadDashboardAction(true);
  }
}
