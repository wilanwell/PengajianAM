import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'app/app_startup.dart';
import 'app/theme/app_theme.dart';
import 'core/config/supabase_config.dart';
import 'core/errors/error_reporter.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  AppErrorReporting.install();

  // Draw behind the system bars on every Android version, matching the
  // behaviour Android 15+ enforces (Play Console edge-to-edge guidance).
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(AppTheme.overlayOnLight);

  runApp(
    AppStartup(
      initialize: () async {
        final supabaseConfig = await SupabaseConfig.load();
        await Supabase.initialize(
          url: supabaseConfig.url,
          publishableKey: supabaseConfig.publishableKey,
          authOptions: const FlutterAuthClientOptions(
            detectSessionInUri: false,
          ),
        );
      },
      child: const ProviderScope(child: App()),
    ),
  );
}
