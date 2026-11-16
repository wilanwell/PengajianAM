import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/platform/browser_bridge.dart';

String guestUuid() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// One durable journal. Serialize reads and writes; failed writes never advance
/// an in-memory "saved" state or erase a pending account transfer.
class GuestLearningStore {
  GuestLearningStore({Future<SharedPreferences> Function()? preferences})
    : _preferences = preferences ?? SharedPreferences.getInstance;
  final Future<SharedPreferences> Function() _preferences;
  static const key = 'guest_learning_v1';
  Future<void>? _queue;

  Future<T> access<T>(
    T Function(Map<String, dynamic>) action, {
    bool save = false,
  }) {
    final operation = (_queue ?? Future<void>.value()).then(
      (_) => withGuestStorageLock(() async {
        final prefs = await _preferences();
        if (kIsWeb) await prefs.reload();
        final raw = prefs.getString(key);
        final data = raw == null
            ? <String, dynamic>{
                'version': 1,
                'id': guestUuid(),
                'active': false,
                'createdAt': DateTime.now().toUtc().toIso8601String(),
                'attempts': <dynamic>[],
                'sessions': <String, dynamic>{},
              }
            : Map<String, dynamic>.from(jsonDecode(raw) as Map);
        if (data['version'] != 1) {
          throw const FormatException('Rekod tetamu tidak dapat dibaca.');
        }
        final result = action(data);
        if (save) {
          try {
            if (!await prefs.setString(key, jsonEncode(data))) {
              throw StateError('Kemajuan tetamu tidak dapat disimpan.');
            }
          } catch (_) {
            // The plugin changes its memory cache before durable storage.
            // A failed write must not look successful on the next read.
            try {
              await prefs.reload();
            } catch (_) {
              /* Retain original error. */
            }
            rethrow;
          }
        }
        return result;
      }),
    );
    _queue = operation.then<void>((_) {}, onError: (Object e, StackTrace s) {});
    return operation;
  }

  Future<bool> get active => access((data) => data['active'] == true);

  Future<T> writeLearning<T>(T Function(Map<String, dynamic>) action) =>
      access((data) {
        if (data['active'] != true || data['sealed'] == true) {
          throw StateError('Sesi tetamu telah ditutup.');
        }
        return action(data);
      }, save: true);

  Future<void> setActive(bool active) => access((data) {
    if (active && data['sealed'] == true && data['transferred'] != true) {
      throw StateError(
        'Log masuk untuk melengkapkan pemindahan kemajuan tetamu.',
      );
    }
    if (active && data['transferred'] == true) {
      data
        ..clear()
        ..addAll({
          'version': 1,
          'id': guestUuid(),
          'attempts': <dynamic>[],
          'sessions': <String, dynamic>{},
          'createdAt': DateTime.now().toUtc().toIso8601String(),
        });
    }
    data['active'] = active;
  }, save: true);

  Future<void> bindToAccount(String userId) => access((data) {
    // A journal reserved by signup cannot leak into a different account.
    if (data['owner'] != null && data['owner'] != userId) return;
    if (data['active'] == true && data['transferred'] != true) {
      data['owner'] = userId;
    }
  }, save: true);

  Future<bool> hasPendingForOtherAccount(String userId) => access(
    (data) =>
        data['owner'] != null &&
        data['owner'] != userId &&
        data['transferred'] != true,
  );

  Future<void> clearForDeletedAccount(String userId) => access((data) {
    if (data['owner'] != userId) return;
    data
      ..clear()
      ..addAll({
        'version': 1,
        'id': guestUuid(),
        'active': false,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'attempts': <dynamic>[],
        'sessions': <String, dynamic>{},
      });
  }, save: true);

  Future<Map<String, dynamic>?> pendingTransfer(String userId) =>
      access((data) {
        if (data['owner'] != userId || data['transferred'] == true) return null;
        data['sealed'] = true;
        return jsonDecode(jsonEncode(data)) as Map<String, dynamic>;
      }, save: true);

  Future<void> acknowledgeTransfer(String userId, String batchId) =>
      access((data) {
        if (data['id'] != batchId || data['owner'] != userId) {
          throw StateError('Identiti pemindahan berubah.');
        }
        data['transferred'] = true;
        data['active'] = false;
      }, save: true);
}
