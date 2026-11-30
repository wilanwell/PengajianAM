import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/data/guest_learning_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Preferences implements SharedPreferences {
  String? durable;
  String? cached;
  bool failWrites = true;
  int reloads = 0;
  @override
  String? getString(String key) => cached;
  @override
  Future<bool> setString(String key, String value) async {
    cached = value;
    if (failWrites) return false;
    durable = value;
    return true;
  }

  @override
  Future<void> reload() async {
    reloads++;
    cached = durable;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'failed guest save cannot look successful in a subsequent read',
    () async {
      final prefs = _Preferences();
      final store = GuestLearningStore(preferences: () async => prefs);
      await expectLater(store.setActive(true), throwsStateError);
      expect(prefs.reloads, 1);
      expect(await store.active, isFalse);
      prefs.failWrites = false;
      await store.setActive(true);
      expect(await store.active, isTrue);
      expect(prefs.durable, isNotNull);
    },
  );

  test(
    'storage access failure propagates and does not poison later operations',
    () async {
      final prefs = _Preferences()..failWrites = false;
      var fail = true;
      final store = GuestLearningStore(
        preferences: () async {
          if (fail) throw StateError('Storage unavailable');
          return prefs;
        },
      );
      await expectLater(store.setActive(true), throwsStateError);
      fail = false;
      await store.setActive(true);
      expect(await store.active, isTrue);
    },
  );
}
