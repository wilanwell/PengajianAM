import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/account_offline/data/account_learning_store.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  test(
    'journal commits attempt and session together and survives reopen',
    () async {
      final factory = newDatabaseFactoryMemory();
      var db = await factory.openDatabase('learning');
      final store = AccountLearningStore(db, 'alice', () => 'alice');
      await store.writeLearning((data) {
        (data['attempts'] as List).add({'id': 'one'});
        (data['sessions'] as Map)['one'] = {'submitted': true};
      });
      await db.close();
      db = await factory.openDatabase('learning');
      final restored = AccountLearningStore(db, 'alice', () => 'alice');
      expect(await restored.access((d) => (d['attempts'] as List).length), 1);
      expect(await restored.access((d) => (d['sessions'] as Map)['one']), {
        'submitted': true,
      });
      await db.close();
    },
  );

  test('failed transaction cannot leave a partial attempt', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('rollback');
    final store = AccountLearningStore(db, 'alice', () => 'alice');
    await expectLater(
      store.writeLearning((d) {
        (d['attempts'] as List).add({'id': 'lost'});
        throw StateError('disk failure');
      }),
      throwsStateError,
    );
    expect(await store.access((d) => d['attempts']), isEmpty);
    await db.close();
  });

  test(
    'owner switch rejects reads and rolls back an in-flight mutation',
    () async {
      final db = await newDatabaseFactoryMemory().openDatabase('owners');
      var current = 'alice';
      final store = AccountLearningStore(db, 'alice', () => current);
      await expectLater(
        store.writeLearning((d) {
          (d['attempts'] as List).add({'id': 'wrong-owner'});
          current = 'bob';
        }),
        throwsStateError,
      );
      await expectLater(store.access((d) => d), throwsStateError);
      final bob = AccountLearningStore(db, 'bob', () => current);
      expect(await bob.access((d) => d['attempts']), isEmpty);
      current = 'alice';
      expect(await store.access((d) => d['attempts']), isEmpty);
      await db.close();
    },
  );

  test('clearing one account preserves the other account', () async {
    final db = await newDatabaseFactoryMemory().openDatabase('clear');
    for (final owner in ['alice', 'bob']) {
      await AccountLearningStore(
        db,
        owner,
        () => owner,
      ).writeLearning((d) => (d['attempts'] as List).add({'id': owner}));
    }
    await AccountLearningStore.clearOwner(db, 'alice');
    expect(
      await AccountLearningStore(
        db,
        'alice',
        () => 'alice',
      ).access((d) => d['attempts']),
      isEmpty,
    );
    expect(
      await AccountLearningStore(
        db,
        'bob',
        () => 'bob',
      ).access((d) => (d['attempts'] as List).length),
      1,
    );
    await db.close();
  });
}
