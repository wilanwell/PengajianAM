import 'dart:convert';

import 'package:sembast/sembast.dart';

import '../../../core/platform/browser_bridge.dart';
import '../../guest/data/guest_learning_store.dart';

/// One account's learning, snapshots and outbox commit in one transaction.
/// Uses a separate database from preferences, so guest data is never repurposed.
class AccountLearningStore extends GuestLearningStore {
  AccountLearningStore(this.database, this.ownerId, this.currentOwner);
  final Database database;
  final String ownerId;
  final String? Function() currentOwner;
  static final records = stringMapStoreFactory.store('account_learning_v1');

  void checkOwner() {
    if (ownerId.isEmpty || currentOwner() != ownerId) {
      throw StateError('Sesi pembelajaran telah berubah.');
    }
  }

  @override
  Future<T> access<T>(
    T Function(Map<String, dynamic>) action, {
    bool save = false,
  }) async {
    checkOwner();
    final result = await withGuestStorageLock(
      () => database.transaction((txn) async {
        checkOwner();
        final saved = await records.record(ownerId).get(txn);
        checkOwner();
        final data = saved == null
            ? <String, dynamic>{
                'version': 1,
                'ownerId': ownerId,
                'id': guestUuid(),
                'active': true,
                'createdAt': DateTime.now().toUtc().toIso8601String(),
                'attempts': <dynamic>[],
                'sessions': <String, dynamic>{},
                'cache': <String, dynamic>{},
                'synced': <String>[],
              }
            : Map<String, dynamic>.from(jsonDecode(jsonEncode(saved)) as Map);
        if (data['version'] != 1 || data['ownerId'] != ownerId) {
          throw const FormatException('Rekod akaun offline tidak sah.');
        }
        final value = action(data);
        checkOwner();
        if (save) {
          if (utf8.encode(jsonEncode(data)).length > 20 * 1024 * 1024) {
            throw StateError(
              'Storan latihan penuh. Sambungkan Internet untuk sync.',
            );
          }
          await records.record(ownerId).put(txn, data);
          checkOwner();
        }
        return value;
      }),
    );
    checkOwner();
    return result;
  }

  static Future<void> clearOwner(Database db, String owner) async {
    await records.record(owner).delete(db);
  }
}
