import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/app_update/data/app_release_policy_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/app_update/data/play_update_gateway.dart';
import 'package:pengajian_am_stpm_objektif/features/app_update/domain/app_release_policy.dart';
import 'package:pengajian_am_stpm_objektif/features/app_update/presentation/app_update_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/app_update/presentation/app_update_listener.dart';

class _FakeRepository implements AppReleasePolicyRepository {
  _FakeRepository(this.policy);
  AppReleasePolicy? policy;
  int loads = 0;

  @override
  Future<AppReleasePolicy?> load() async {
    loads++;
    return policy;
  }
}

class _FakeGateway implements PlayUpdateGateway {
  PlayUpdateOffer offer = PlayUpdateOffer.none;
  bool downloadSucceeds = true;
  bool immediateSucceeds = false;
  int completed = 0;
  int immediate = 0;
  int storeOpened = 0;

  @override
  Future<PlayUpdateOffer> checkForUpdate() async => offer;

  @override
  Future<bool> startFlexibleUpdate() async => downloadSucceeds;

  @override
  Future<void> completeFlexibleUpdate() async => completed++;

  @override
  Future<bool> performImmediateUpdate() async {
    immediate++;
    return immediateSucceeds;
  }

  @override
  Future<void> openStorePage() async => storeOpened++;
}

ProviderContainer _container({
  required _FakeRepository repository,
  required _FakeGateway gateway,
  int build = 16,
  bool androidUpdates = true,
}) {
  final container = ProviderContainer(
    overrides: [
      androidUpdatesEnabledProvider.overrideWithValue(androidUpdates),
      appReleasePolicyRepositoryProvider.overrideWithValue(repository),
      playUpdateGatewayProvider.overrideWithValue(gateway),
      currentAppBuildProvider.overrideWithValue(() async => build),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('AppReleasePolicy', () {
    test('requires an update only below the minimum build', () {
      const policy = AppReleasePolicy(minSupportedBuild: 17);
      expect(policy.requiresUpdate(16), isTrue);
      expect(policy.requiresUpdate(17), isFalse);
      expect(policy.requiresUpdate(18), isFalse);
    });

    test('never blocks when the installed build is unknown', () {
      const policy = AppReleasePolicy(minSupportedBuild: 99);
      expect(policy.requiresUpdate(0), isFalse);
    });
  });

  group('AppUpdateController', () {
    test('web never reads Android policy or opens Google Play', () async {
      final repository = _FakeRepository(
        const AppReleasePolicy(minSupportedBuild: 999),
      );
      final gateway = _FakeGateway()..offer = PlayUpdateOffer.flexible;
      final container = _container(
        repository: repository,
        gateway: gateway,
        androidUpdates: false,
      );
      final controller = container.read(appUpdateControllerProvider.notifier);
      await controller.check();
      await controller.updateNow();
      expect(repository.loads, 0);
      expect(gateway.storeOpened, 0);
      expect(gateway.immediate, 0);
      expect(
        container.read(appUpdateControllerProvider).status,
        AppUpdateStatus.idle,
      );
    });

    test('blocks when the build is below the server minimum', () async {
      final gateway = _FakeGateway()..offer = PlayUpdateOffer.flexible;
      final container = _container(
        repository: _FakeRepository(
          const AppReleasePolicy(
            minSupportedBuild: 17,
            message: 'Sila kemas kini.',
          ),
        ),
        gateway: gateway,
      );

      await container.read(appUpdateControllerProvider.notifier).check();

      final state = container.read(appUpdateControllerProvider);
      expect(state.status, AppUpdateStatus.required);
      expect(state.message, 'Sila kemas kini.');
    });

    test('offers a flexible update when Play has one', () async {
      final gateway = _FakeGateway()..offer = PlayUpdateOffer.flexible;
      final container = _container(
        repository: _FakeRepository(
          const AppReleasePolicy(minSupportedBuild: 1),
        ),
        gateway: gateway,
      );
      final controller = container.read(appUpdateControllerProvider.notifier);

      await controller.check();
      expect(
        container.read(appUpdateControllerProvider).status,
        AppUpdateStatus.available,
      );

      await controller.startUpdate();
      expect(
        container.read(appUpdateControllerProvider).status,
        AppUpdateStatus.readyToInstall,
      );

      await controller.install();
      expect(gateway.completed, 1);
    });

    test(
      'stays idle when the policy cannot be read and Play has nothing',
      () async {
        final container = _container(
          repository: _FakeRepository(null),
          gateway: _FakeGateway(),
        );

        await container.read(appUpdateControllerProvider.notifier).check();

        expect(
          container.read(appUpdateControllerProvider).status,
          AppUpdateStatus.idle,
        );
      },
    );

    test('a cancelled download returns to idle', () async {
      final gateway = _FakeGateway()
        ..offer = PlayUpdateOffer.flexible
        ..downloadSucceeds = false;
      final container = _container(
        repository: _FakeRepository(null),
        gateway: gateway,
      );
      final controller = container.read(appUpdateControllerProvider.notifier);

      await controller.check();
      await controller.startUpdate();

      expect(
        container.read(appUpdateControllerProvider).status,
        AppUpdateStatus.idle,
      );
    });

    test('unblocks once the installed build meets the minimum', () async {
      final repository = _FakeRepository(
        const AppReleasePolicy(minSupportedBuild: 17),
      );
      final container = _container(
        repository: repository,
        gateway: _FakeGateway(),
      );
      final controller = container.read(appUpdateControllerProvider.notifier);

      await controller.check();
      expect(
        container.read(appUpdateControllerProvider).status,
        AppUpdateStatus.required,
      );

      repository.policy = const AppReleasePolicy(minSupportedBuild: 16);
      await controller.check();
      expect(
        container.read(appUpdateControllerProvider).status,
        AppUpdateStatus.idle,
      );
    });

    test(
      'falls back to the store page when Play cannot update in-app',
      () async {
        final gateway = _FakeGateway();
        final container = _container(
          repository: _FakeRepository(null),
          gateway: gateway,
        );

        await container.read(appUpdateControllerProvider.notifier).updateNow();

        expect(gateway.immediate, 1);
        expect(gateway.storeOpened, 1);
      },
    );
  });

  group('AppUpdateListener', () {
    Widget app(ProviderContainer container) {
      final messengerKey = GlobalKey<ScaffoldMessengerState>();
      return UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          scaffoldMessengerKey: messengerKey,
          builder: (context, child) => AppUpdateListener(
            scaffoldMessengerKey: messengerKey,
            child: child!,
          ),
          home: const Scaffold(body: Text('Laman utama')),
        ),
      );
    }

    testWidgets('shows the blocking screen when an update is required', (
      tester,
    ) async {
      final gateway = _FakeGateway();
      final container = _container(
        repository: _FakeRepository(
          const AppReleasePolicy(minSupportedBuild: 17),
        ),
        gateway: gateway,
      );

      await tester.pumpWidget(app(container));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app-update-required')), findsOneWidget);
      expect(find.text('Kemas kini diperlukan'), findsOneWidget);

      await tester.tap(find.byKey(const Key('app-update-required-button')));
      await tester.pump();
      expect(gateway.storeOpened, 1);
    });

    testWidgets('prompts for a flexible update without blocking', (
      tester,
    ) async {
      final container = _container(
        repository: _FakeRepository(null),
        gateway: _FakeGateway()..offer = PlayUpdateOffer.flexible,
      );

      await tester.pumpWidget(app(container));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byKey(const Key('app-update-available')), findsOneWidget);
      expect(find.byKey(const Key('app-update-required')), findsNothing);
      expect(find.text('Laman utama'), findsOneWidget);
    });
  });
}
