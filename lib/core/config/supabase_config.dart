import 'dart:convert';

import 'package:flutter/services.dart';

class SupabaseConfig {
  const SupabaseConfig({required this.url, required this.publishableKey});

  const SupabaseConfig.fromEnvironment()
    : url = const String.fromEnvironment('SUPABASE_URL'),
      publishableKey = const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  final String url;
  final String publishableKey;

  /// Standard builds use the bundled public config; complete environment
  /// overrides can target another project without changing the bundled file.
  static Future<SupabaseConfig> load({
    SupabaseConfig environment = const SupabaseConfig.fromEnvironment(),
    AssetBundle? bundle,
  }) async {
    final environmentUrl = environment.url.trim();
    final environmentKey = environment.publishableKey.trim();
    if (environmentUrl.isNotEmpty && environmentKey.isNotEmpty) {
      final config = SupabaseConfig(
        url: environmentUrl,
        publishableKey: environmentKey,
      );
      config.validate();
      return config;
    }

    final values =
        jsonDecode(
              await (bundle ?? rootBundle).loadString('config/supabase.json'),
            )
            as Map<String, dynamic>;
    final bundled = SupabaseConfig(
      url: (values['SUPABASE_URL'] as String).trim(),
      publishableKey: (values['SUPABASE_PUBLISHABLE_KEY'] as String).trim(),
    );
    bundled.validate();

    // A partial override matching the bundled project is harmless. Reject
    // mismatched partial overrides rather than mixing two projects' values.
    if ((environmentUrl.isNotEmpty && environmentUrl != bundled.url) ||
        (environmentKey.isNotEmpty &&
            environmentKey != bundled.publishableKey)) {
      throw StateError(
        'Untuk projek lain, tetapkan kedua-dua SUPABASE_URL dan '
        'SUPABASE_PUBLISHABLE_KEY.',
      );
    }
    return bundled;
  }

  void validate() {
    final normalizedUrl = url.trim();
    final normalizedKey = publishableKey.trim();

    if (normalizedUrl.isEmpty) {
      throw StateError(
        'SUPABASE_URL belum ditetapkan. '
        'Jalankan aplikasi menggunakan --dart-define.',
      );
    }

    final parsedUrl = Uri.tryParse(normalizedUrl);

    if (parsedUrl == null ||
        parsedUrl.scheme != 'https' ||
        parsedUrl.host.isEmpty) {
      throw StateError(
        'SUPABASE_URL tidak sah. '
        'Gunakan HTTPS Project URL daripada Supabase.',
      );
    }

    if (normalizedKey.isEmpty) {
      throw StateError(
        'SUPABASE_PUBLISHABLE_KEY belum ditetapkan. '
        'Jalankan aplikasi menggunakan --dart-define.',
      );
    }

    if (!normalizedKey.startsWith('sb_publishable_')) {
      throw StateError(
        'Gunakan publishable key yang bermula dengan '
        'sb_publishable_. Jangan gunakan secret key.',
      );
    }
  }
}
