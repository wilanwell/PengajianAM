import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/presentation/providers/network_request_executor_provider.dart';
import '../../../../core/services/supabase_client_provider.dart';
import '../../../progress/presentation/controllers/user_progress_controller.dart';
import '../../data/repositories/supabase_profile_photo_repository.dart';
import '../../domain/repositories/profile_photo_repository.dart';
import '../services/profile_photo_picker.dart';

final profilePhotoRepositoryProvider = Provider<ProfilePhotoRepository>(
  (ref) => SupabaseProfilePhotoRepository(
    ref.read(supabaseClientProvider),
    ref.read(networkRequestExecutorProvider),
  ),
);

final profilePhotoPickerProvider = Provider<ProfilePhotoPicker>(
  (ref) => ProfilePhotoPicker(),
);

final profilePhotoUrlProvider = FutureProvider.autoDispose
    .family<String, String>((ref, path) async {
      ref.watch(
        userProgressControllerProvider.select((progress) => progress.userId),
      );
      final url = await ref
          .watch(profilePhotoRepositoryProvider)
          .createSignedUrl(path);
      if (!ref.mounted) return url;
      // Renew while displayed, before the five-minute private URL expires.
      final timer = Timer(const Duration(minutes: 4), ref.invalidateSelf);
      ref.onDispose(timer.cancel);
      return url;
    });
