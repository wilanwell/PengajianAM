import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/data/guest_learning_store.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/presentation/guest_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Gateway implements GuestImportGateway {
  @override
  String? currentUserId = 'account-a';
  bool fail = false;
  bool switchAccount = false;
  bool incomplete = false;
  int calls = 0;
  final recorded = <String>{};
  final receivedOwners = <String>[];
  @override
  Future<Object?> importAttempts(String userId, List<dynamic> attempts) async {
    calls++;
    receivedOwners.add(userId);
    for (final a in attempts) {
      recorded.add(a['id']);
    }
    if (fail) throw StateError('Network failed after commit');
    if (switchAccount) currentUserId = 'account-b';
    return {'acceptedCount': incomplete ? 0 : attempts.length};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late GuestLearningStore store;
  late ProviderContainer container;
  late Gateway gateway;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = GuestLearningStore();
    await store.setActive(true);
    await store.access((d) {
      d['attempts'] = [
        {'id': 'attempt-a'},
      ];
    }, save: true);
    await store.bindToAccount('account-a');
    gateway = Gateway();
    container = ProviderContainer(
      overrides: [
        guestLearningStoreProvider.overrideWithValue(store),
        guestImportGatewayProvider.overrideWithValue(gateway),
      ],
    );
  });
  tearDown(() => container.dispose());
  test(
    'confirmed transfer acknowledges only intended account and keeps archived local copy',
    () async {
      await container
          .read(guestTransferProvider.notifier)
          .transfer('account-a');
      expect(gateway.receivedOwners, ['account-a']);
      expect(await store.pendingTransfer('account-a'), isNull);
      expect(await store.access((d) => (d['attempts'] as List).length), 1);
      expect(container.read(guestModeProvider), false);
      expect(container.read(guestTransferProvider), isNull);
    },
  );
  test(
    'network failure after commit retains sealed journal; retry does not duplicate IDs',
    () async {
      gateway.fail = true;
      await container
          .read(guestTransferProvider.notifier)
          .transfer('account-a');
      expect(container.read(guestTransferProvider), isNotNull);
      expect(await store.pendingTransfer('account-a'), isNotNull);
      await expectLater(
        store.writeLearning((d) {
          d['attempts'] = [];
        }),
        throwsStateError,
      );
      gateway.fail = false;
      await container
          .read(guestTransferProvider.notifier)
          .transfer('account-a');
      expect(gateway.calls, 2);
      expect(gateway.recorded, {'attempt-a'});
      expect(await store.pendingTransfer('account-a'), isNull);
    },
  );
  test(
    'switching accounts during request never acknowledges the old journal',
    () async {
      gateway.switchAccount = true;
      await container
          .read(guestTransferProvider.notifier)
          .transfer('account-a');
      expect(await store.pendingTransfer('account-a'), isNotNull);
      expect(await store.pendingTransfer('account-b'), isNull);
      expect(container.read(guestTransferProvider), isNotNull);
    },
  );
  test('missing server acknowledgement retains local progress', () async {
    gateway.incomplete = true;
    await container.read(guestTransferProvider.notifier).transfer('account-a');
    expect(await store.pendingTransfer('account-a'), isNotNull);
    expect(container.read(guestTransferProvider), isNotNull);
  });
  test(
    'another logged-in account does not receive reserved guest records',
    () async {
      await container
          .read(guestTransferProvider.notifier)
          .transfer('account-b');
      expect(gateway.calls, 0);
      expect(await store.pendingTransfer('account-a'), isNotNull);
    },
  );
  test('large journals are sent in bounded retry-safe batches', () async {
    await store.access((d) {
      d['attempts'] = List.generate(123, (i) => {'id': 'attempt-$i'});
    }, save: true);
    await container.read(guestTransferProvider.notifier).transfer('account-a');
    expect(gateway.calls, 3);
    expect(gateway.recorded, hasLength(123));
    expect(await store.pendingTransfer('account-a'), isNull);
  });
}
