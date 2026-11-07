import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/errors/error_reporter.dart';
import '../../../../core/network/domain/services/network_request_executor.dart';
import '../../domain/entities/profile_photo_file.dart';
import '../../domain/repositories/profile_photo_repository.dart';

class SupabaseProfilePhotoRepository implements ProfilePhotoRepository {
  const SupabaseProfilePhotoRepository(this._client, this._executor);
  static const bucket = 'profile-photos-v2';
  final SupabaseClient _client;
  final NetworkRequestExecutor _executor;

  @override
  Future<String> upload({
    required String userId,
    required ProfilePhotoFile photo,
  }) async {
    _ensureUser(userId);
    final checked = ProfilePhotoFile.fromBytes(photo.bytes);
    await _executor.run(
      request: () => _client.rpc(
        'accept_profile_content_policy',
        params: {'p_version': '1.0'},
      ),
    );
    _ensureUser(userId);
    await _checkCapacity(userId);
    _ensureUser(userId);
    try {
      final response = await _executor.run(
        timeout: const Duration(seconds: 60),
        request: () => _client.functions.invoke(
          'profile-photo-upload',
          body: checked.bytes,
          headers: {'Content-Type': checked.contentType},
        ),
      );
      _ensureUser(userId);
      final data = response.data;
      if (data is! Map || data['success'] != true || data['path'] is! String) {
        throw StateError('Foto tidak dapat dimuat naik.');
      }
      final path = data['path'] as String;
      _validatePath(path);
      return path;
    } on FunctionException {
      // Storage deliberately masks SQL exception text. Check authoritative
      // capacity again to explain a concurrent request that took the last slot.
      try {
        await _checkCapacity(userId);
      } on FormatException {
        rethrow;
      } catch (error, stackTrace) {
        reportError(error, stackTrace);
        // Preserve the original upload error when the status request also fails.
      }
      rethrow;
    }
  }

  Future<void> _checkCapacity(String userId) async {
    _ensureUser(userId);
    final response = await _executor.run(
      request: () => _client.functions.invoke('profile-photo-cleanup'),
    );
    _ensureUser(userId);
    final data = response.data;
    if (data is! Map ||
        data['success'] != true ||
        data['remainingSlots'] is! num) {
      throw StateError('Status storan foto tidak dapat disahkan.');
    }
    if (data['photosReady'] == false) {
      throw const FormatException(
        'Penyelenggaraan foto sedang dijalankan. Sila cuba sebentar lagi.',
      );
    }
    if (data['deletingAccount'] == true) {
      throw const FormatException(
        'Pemadaman akaun sedang diproses. Cuba semula pemadaman akaun.',
      );
    }
    if (data['photosRestricted'] == true) {
      throw const FormatException(
        'Muat naik foto disekat oleh moderator. Hubungi sokongan untuk rayuan.',
      );
    }
    if ((data['remainingSlots'] as num) <= 0) {
      throw const FormatException(
        'Had foto sementara telah dicapai. Cuba simpan semula selepas foto lama dibersihkan, atau cuba lagi selepas 24 jam.',
      );
    }
  }

  @override
  Future<String> createSignedUrl(String path) {
    _validatePath(path);
    if (_client.auth.currentUser == null) {
      throw StateError('Sesi pengguna tidak tersedia.');
    }
    return _executor.run(
      request: () => _client.storage.from(bucket).createSignedUrl(path, 300),
    );
  }

  @override
  Future<void> removeUnused(String path) async {
    _validatePath(path);
    if (_client.auth.currentUser == null) return;
    await _executor.run(
      request: () => _client.functions.invoke(
        'profile-photo-cleanup',
        body: {'unusedPhotoPath': path},
      ),
    );
  }

  void _ensureUser(String userId) {
    if (userId.isEmpty || _client.auth.currentUser?.id != userId) {
      throw StateError('Sesi pengguna telah berubah. Sila buka semula profil.');
    }
  }

  void _validatePath(String path) {
    if (!RegExp(r'^[a-f0-9]{32}\.(jpg|png|webp)$').hasMatch(path)) {
      throw const FormatException('Foto profil tidak sah.');
    }
  }
}
