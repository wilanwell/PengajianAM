import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/error_reporter.dart';
import '../domain/app_release_policy.dart';

abstract interface class AppReleasePolicyRepository {
  /// The current policy, or null when it cannot be read (offline, error).
  /// A missing policy must never block the app.
  Future<AppReleasePolicy?> load();
}

class SupabaseAppReleasePolicyRepository implements AppReleasePolicyRepository {
  const SupabaseAppReleasePolicyRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<AppReleasePolicy?> load() async {
    try {
      final row = await _client
          .from('app_release_policy')
          .select('min_supported_build, message')
          .eq('platform', 'android')
          .maybeSingle()
          .timeout(const Duration(seconds: 8));
      if (row == null) return null;
      final minBuild = row['min_supported_build'];
      if (minBuild is! int) return null;
      final message = row['message'];
      return AppReleasePolicy(
        minSupportedBuild: minBuild,
        message: message is String && message.trim().isNotEmpty
            ? message.trim()
            : null,
      );
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      return null;
    }
  }
}
