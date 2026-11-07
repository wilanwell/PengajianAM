import '../entities/user_profile_details.dart';
import '../entities/user_progress.dart';

abstract interface class UserProgressRepository {
  Future<UserProgress?> loadProgress();

  /// Dalam Supabase implementation, method ini hanya
  /// mengemas kini data profil yang dibenarkan pengguna,
  /// terutamanya display name.
  Future<void> saveProgress(UserProgress progress);

  /// Atomically updates profile fields only, retaining all learning history.
  Future<void> updateProfile({
    required String userId,
    required UserProfileDetails details,
  });

  /// Reset progress melalui secure database RPC.
  Future<void> clearProgress();
}
