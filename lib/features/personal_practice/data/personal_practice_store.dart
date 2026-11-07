import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/errors/error_reporter.dart';
import '../domain/personal_practice_models.dart';

/// Device-local, separately scoped learning. No Auth tokens or profile fields.
class PersonalPracticeStore {
  PersonalPracticeStore({Future<SharedPreferences> Function()? preferences})
    : _preferences = preferences ?? SharedPreferences.getInstance;
  final Future<SharedPreferences> Function() _preferences;
  static const prefix = 'personal_practice_v1_';
  // The application keeps one provider-owned store across account changes.
  Future<void>? _queue;

  Future<T> _serialized<T>(Future<T> Function() action) {
    final operation = (_queue ?? Future<void>.value()).then((_) => action());
    _queue = operation.then<void>((_) {}, onError: (Object e, StackTrace s) {});
    return operation;
  }

  String _key(String owner) {
    if (!RegExp(r'^(guest|account):[a-zA-Z0-9_-]+$').hasMatch(owner)) {
      throw const FormatException('Pemilik latihan tidak sah.');
    }
    return '$prefix$owner';
  }

  Map<String, dynamic> _read(SharedPreferences prefs, String owner) {
    final raw = prefs.getString(_key(owner));
    if (raw == null) return {'version': 1, 'sessions': <String, dynamic>{}};
    final data = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    if (data['version'] != 1 || data['sessions'] is! Map) {
      throw const FormatException('Rekod latihan peribadi tidak dapat dibaca.');
    }
    return data;
  }

  Future<void> _write(
    SharedPreferences prefs,
    String owner,
    Map<String, dynamic> data,
  ) async {
    try {
      if (!await prefs.setString(_key(owner), jsonEncode(data))) {
        throw StateError('Latihan belum disimpan. Sila cuba semula.');
      }
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      // SharedPreferences updates its memory cache before the platform write.
      // Reload so a failed save cannot look durable on the next read.
      try {
        await prefs.reload();
      } catch (error, stackTrace) {
        reportError(error, stackTrace);
        /* Keep the original failure. */
      }
      rethrow;
    }
  }

  Future<List<PersonalPracticeSession>> sessions(String owner) =>
      _serialized(() async {
        final data = _read(await _preferences(), owner);
        if (data['migratedTo'] != null) {
          throw StateError('Sesi pembelajaran telah berubah.');
        }
        return (data['sessions'] as Map).values
            .map(
              (s) => PersonalPracticeSession.fromJson(
                Map<String, dynamic>.from(s as Map),
              ),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      });
  Future<PersonalPracticeSession> update(
    String owner,
    String id,
    PersonalPracticeSession Function(PersonalPracticeSession?) action, {
    required Future<bool> Function() isCurrentOwner,
    bool requireNoDraft = false,
  }) => _serialized(() async {
    if (!await isCurrentOwner()) {
      throw StateError('Sesi pembelajaran telah berubah.');
    }
    final prefs = await _preferences();
    final data = _read(prefs, owner);
    if (data['migratedTo'] != null) {
      throw StateError('Sesi pembelajaran telah berubah.');
    }
    final sessions = Map<String, dynamic>.from(data['sessions'] as Map);
    final raw = sessions[id] as Map?;
    if (requireNoDraft &&
        raw == null &&
        sessions.values.any((s) => (s as Map)['completedAt'] == null)) {
      throw StateError('Sambung latihan tersimpan dahulu.');
    }
    final previous = raw == null
        ? null
        : PersonalPracticeSession.fromJson(Map<String, dynamic>.from(raw));
    final value = action(previous);
    if (value.id != id) {
      throw const FormatException('Sesi latihan tidak sepadan.');
    }
    if (!await isCurrentOwner()) {
      throw StateError('Sesi pembelajaran telah berubah.');
    }
    sessions[id] = value.toJson();
    data['sessions'] = sessions;
    await _write(prefs, owner, data);
    return value;
  });

  Future<void> migrateGuest(
    String guestId,
    String userId,
  ) => _serialized(() async {
    final prefs = await _preferences();
    final sourceOwner = 'guest:$guestId';
    final targetOwner = 'account:$userId';
    final source = _read(prefs, sourceOwner);
    if (source['migratedTo'] != null && source['migratedTo'] != targetOwner) {
      throw StateError('Rekod latihan telah dipautkan kepada akaun lain.');
    }
    if (source['reservedFor'] != null && source['reservedFor'] != targetOwner) {
      throw StateError('Rekod latihan telah dipautkan kepada akaun lain.');
    }
    final incoming = Map<String, dynamic>.from(source['sessions'] as Map);
    if (incoming.isEmpty) return;
    source['reservedFor'] = targetOwner;
    await _write(prefs, sourceOwner, source);
    final target = _read(prefs, targetOwner);
    final existing = Map<String, dynamic>.from(target['sessions'] as Map);
    for (final entry in incoming.entries) {
      // Destination-first; retry never duplicates a session or overwrites an
      // account's later answers. Drafts move along with completed sessions.
      existing.putIfAbsent(entry.key, () => entry.value);
    }
    target['sessions'] = existing;
    await _write(prefs, targetOwner, target);
    source['migratedTo'] = targetOwner;
    await _write(prefs, sourceOwner, source);
  });

  Future<void> clearOwner(String owner) => _serialized(() async {
    final prefs = await _preferences();
    await _remove(prefs, _key(owner));
    // Remove only archives already assigned to this account.
    if (owner.startsWith('account:')) {
      for (final key
          in prefs
              .getKeys()
              .where((k) => k.startsWith('${prefix}guest:'))
              .toList()) {
        final raw = prefs.getString(key);
        if (raw != null) {
          final archive = jsonDecode(raw) as Map;
          if (archive['migratedTo'] == owner ||
              archive['reservedFor'] == owner) {
            await _remove(prefs, key);
          }
        }
      }
    }
  });

  Future<void> _remove(SharedPreferences prefs, String key) async {
    try {
      if (!await prefs.remove(key)) {
        throw StateError('Rekod latihan belum dipadam.');
      }
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      try {
        await prefs.reload();
      } catch (error, stackTrace) {
        reportError(error, stackTrace);
        /* Keep original failure. */
      }
      rethrow;
    }
  }

  Future<void> discardDraft(
    String owner,
    String id, {
    required Future<bool> Function() isCurrentOwner,
  }) => _serialized(() async {
    if (!await isCurrentOwner()) {
      throw StateError('Sesi pembelajaran telah berubah.');
    }
    final prefs = await _preferences();
    final data = _read(prefs, owner);
    if (data['migratedTo'] != null) {
      throw StateError('Sesi pembelajaran telah berubah.');
    }
    final sessions = Map<String, dynamic>.from(data['sessions'] as Map);
    final previous = sessions[id] as Map?;
    if (previous == null) return;
    if (previous['completedAt'] != null) {
      throw StateError(
        'Rekod latihan selesai tidak boleh dibuang sebagai draf.',
      );
    }
    if (!await isCurrentOwner()) {
      throw StateError('Sesi pembelajaran telah berubah.');
    }
    sessions.remove(id);
    data['sessions'] = sessions;
    await _write(prefs, owner, data);
  });
}
