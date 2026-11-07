import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/repositories/account_deletion_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/presentation/controllers/account_deletion_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/data/guest_learning_store.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/presentation/guest_providers.dart';
import 'package:pengajian_am_stpm_objektif/features/personal_practice/data/personal_practice_dependencies.dart';
import 'package:pengajian_am_stpm_objektif/features/personal_practice/data/personal_practice_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/personal_practice/data/personal_practice_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'personal_practice_test.dart' show loadCatalog, PracticeMistakes;

class _Deletion extends Fake implements AccountDeletionRepository {
  _Deletion({this.fail = false});
  final bool fail;
  @override
  Future<void> deleteAccount({required String currentPassword}) async {
    if (fail) throw StateError('Deletion failed');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final switchAccount in [false, true]) {
    test(
      'account cleanup preserves other owners, switch=$switchAccount',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = PersonalPracticeStore();
        final catalog = loadCatalog();
        for (final owner in ['account:a', 'account:b']) {
          final repo = PersonalPracticeRepository(
            owner: owner,
            catalog: catalog,
            store: store,
            mistakeBook: PracticeMistakes(),
            isCurrentOwner: () async => true,
          );
          await repo.start((await repo.dashboard()).plan);
        }
        final guest = GuestLearningStore();
        await guest.setActive(true);
        await guest.bindToAccount('b');
        var current = 'a';
        var signOuts = 0;
        final container = ProviderContainer(
          overrides: [
            accountDeletionRepositoryProvider.overrideWithValue(_Deletion()),
            accountDeletionSessionIdProvider.overrideWithValue(() => current),
            accountDeletionLocalSignOutProvider.overrideWithValue(() async {
              signOuts++;
            }),
            personalPracticeStoreProvider.overrideWithValue(store),
            guestLearningStoreProvider.overrideWithValue(guest),
          ],
        );
        addTearDown(container.dispose);
        final controller = container.read(
          accountDeletionControllerProvider.notifier,
        );
        expect(
          await controller.deleteAccount(
            currentPassword: 'disposable-test-password',
          ),
          true,
        );
        if (switchAccount) current = 'b';
        await controller.clearLocalSessionAfterDeletion();
        expect(await store.sessions('account:a'), isEmpty);
        expect(await store.sessions('account:b'), hasLength(1));
        expect(await guest.access((d) => d['owner']), 'b');
        expect(signOuts, switchAccount ? 0 : 1);
      },
    );
  }

  test('failed deletion never removes personal records or signs out', () async {
    SharedPreferences.setMockInitialValues({});
    final store = PersonalPracticeStore();
    final catalog = loadCatalog();
    final repo = PersonalPracticeRepository(
      owner: 'account:a',
      catalog: catalog,
      store: store,
      mistakeBook: PracticeMistakes(),
      isCurrentOwner: () async => true,
    );
    await repo.start((await repo.dashboard()).plan);
    var signOuts = 0;
    final container = ProviderContainer(
      overrides: [
        accountDeletionRepositoryProvider.overrideWithValue(
          _Deletion(fail: true),
        ),
        accountDeletionSessionIdProvider.overrideWithValue(() => 'a'),
        accountDeletionLocalSignOutProvider.overrideWithValue(() async {
          signOuts++;
        }),
        personalPracticeStoreProvider.overrideWithValue(store),
      ],
    );
    addTearDown(container.dispose);
    final controller = container.read(
      accountDeletionControllerProvider.notifier,
    );
    expect(
      await controller.deleteAccount(
        currentPassword: 'disposable-test-password',
      ),
      false,
    );
    await controller.clearLocalSessionAfterDeletion();
    expect(await store.sessions('account:a'), hasLength(1));
    expect(signOuts, 0);
  });
}
