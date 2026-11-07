import 'package:flutter/material.dart';

import '../../../../core/presentation/widgets/current_user_avatar.dart';
import '../../../../core/presentation/widgets/user_avatar.dart';
import '../../domain/entities/leaderboard_entry.dart';

class LeaderboardAvatar extends StatelessWidget {
  const LeaderboardAvatar({required this.entry, this.radius = 20, super.key});

  final LeaderboardEntry entry;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (entry.isCurrentUser) {
      return CurrentUserAvatar(radius: radius);
    }
    return UserAvatar(
      displayName: entry.nickname,
      avatarId: entry.avatarId,
      photoPath: entry.photoPath,
      radius: radius,
    );
  }
}
