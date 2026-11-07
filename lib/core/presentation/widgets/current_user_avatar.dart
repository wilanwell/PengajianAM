import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../features/progress/presentation/controllers/user_progress_controller.dart';
import 'user_avatar.dart';

/// Reads the latest saved identity even while dashboard/ranking data is cached.
class CurrentUserAvatar extends ConsumerWidget {
  const CurrentUserAvatar({this.radius = 36, super.key});

  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final identity = ref.watch(
      userProgressControllerProvider.select(
        (progress) =>
            (progress.displayName, progress.avatarId, progress.photoPath),
      ),
    );
    return UserAvatar(
      displayName: identity.$1,
      avatarId: identity.$2,
      photoPath: identity.$3,
      radius: radius,
    );
  }
}
