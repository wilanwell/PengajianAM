import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'app/app_startup.dart';
import 'app/theme/app_colors.dart';
import 'core/config/supabase_config.dart';
import 'core/errors/error_reporter.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  AppErrorReporting.install();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      systemNavigationBarColor: AppColors.surfaceMuted,
      systemNavigationBarDividerColor: AppColors.border,
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarContrastEnforced: false,
    ),
  );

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
