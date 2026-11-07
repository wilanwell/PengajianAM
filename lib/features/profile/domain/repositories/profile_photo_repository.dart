import '../entities/profile_photo_file.dart';

abstract class ProfilePhotoRepository {
  Future<String> upload({
    required String userId,
    required ProfilePhotoFile photo,
  });
  Future<String> createSignedUrl(String path);

  /// Storage policy prevents removing a photo still referenced by the profile.
  Future<void> removeUnused(String path);
}
