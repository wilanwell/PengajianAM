import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/presentation/widgets/network_status_banner_listener.dart';
import '../core/pwa/pwa_listener.dart';
import '../features/app_update/presentation/app_update_listener.dart';
import '../features/authentication/presentation/widgets/auth_callback_navigation_listener.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

/// Root widget of the application.
class App extends ConsumerWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'Pengajian AM STPM Objektif',
      theme: AppTheme.light,

      /*
       * Satu ScaffoldMessenger digunakan untuk
       * seluruh aplikasi.
       *
       * Ini membolehkan banner offline kekal
       * dipaparkan walaupun pengguna bertukar
       * halaman atau tab.
       */
      scaffoldMessengerKey: rootScaffoldMessengerKey,

      routerConfig: router,

      /*
       * Shell PWA mengawal akses tab sebelum listener akaun dan router
       * dipasang. Android menggunakan child terus tanpa shell browser.
       *
       * 1. Auth callback navigation (e-mel disahkan, reset kata laluan)
       * 2. Network status banner
       * 3. Android app updates
       */
      builder: (context, child) {
        return PwaListener(
          navigatorKey: router.routerDelegate.navigatorKey,
          child: AuthCallbackNavigationListener(
            child: NetworkStatusBannerListener(
              scaffoldMessengerKey: rootScaffoldMessengerKey,
              child: AppUpdateListener(
                scaffoldMessengerKey: rootScaffoldMessengerKey,
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
        );
      },
    );
  }
}
