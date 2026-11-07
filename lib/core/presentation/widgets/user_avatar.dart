import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../features/profile/presentation/providers/profile_photo_providers.dart';

/// Renders the persisted avatar choice consistently at every size.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    required this.displayName,
    required this.avatarId,
    this.photoPath,
    this.previewBytes,
    this.radius = 36,
    super.key,
  });

  final String displayName;
  final String avatarId;
  final String? photoPath;
  final Uint8List? previewBytes;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final words = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    final initials = words.isEmpty
        ? 'PA'
        : words.length == 1
        ? String.fromCharCodes(words.first.runes.take(2)).toUpperCase()
        : '${String.fromCharCode(words.first.runes.first)}'
                  '${String.fromCharCode(words.last.runes.first)}'
              .toUpperCase();
    final icon = switch (avatarId) {
      'book' => Icons.menu_book_rounded,
      'graduation' => Icons.school_rounded,
      _ => null,
    };

    final fallback = CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.accentGold,
      foregroundColor: AppColors.primaryText,
      child: icon == null
          ? Text(
              initials,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: radius * .65,
                color: AppColors.primaryText,
              ),
            )
          : Icon(icon, size: radius),
    );
    if (previewBytes != null) {
      return _PhotoFrame(
        radius: radius,
        displayName: displayName,
        child: Image.memory(
          previewBytes!,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, error, stack) => fallback,
        ),
      );
    }
    if (photoPath != null) {
      return _SavedPhoto(
        path: photoPath!,
        displayName: displayName,
        radius: radius,
        fallback: fallback,
      );
    }
    return fallback;
  }
}

class _SavedPhoto extends ConsumerWidget {
  const _SavedPhoto({
    required this.path,
    required this.displayName,
    required this.radius,
    required this.fallback,
  });
  final String path;
  final String displayName;
  final double radius;
  final Widget fallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(profilePhotoUrlProvider(path));
    return _PhotoFrame(
      radius: radius,
      displayName: displayName,
      child: url.when(
        skipLoadingOnRefresh: true,
        data: (url) => Image.network(
          url,
          fit: BoxFit.cover,
          cacheWidth: (radius * 2 * MediaQuery.devicePixelRatioOf(context))
              .ceil()
              .clamp(16, 512),
          gaplessPlayback: true,
          loadingBuilder: (_, child, progress) =>
              progress == null ? child : _loading,
          errorBuilder: (_, error, stack) => fallback,
        ),
        loading: () => _loading,
        error: (_, stack) => fallback,
      ),
    );
  }

  Widget get _loading => Center(
    child: SizedBox(
      width: radius * .65,
      height: radius * .65,
      child: const CircularProgressIndicator(strokeWidth: 2),
    ),
  );
}

class _PhotoFrame extends StatelessWidget {
  const _PhotoFrame({
    required this.radius,
    required this.displayName,
    required this.child,
  });
  final double radius;
  final String displayName;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'Foto profil $displayName',
    child: ClipOval(
      child: SizedBox.square(
        dimension: radius * 2,
        child: ColoredBox(color: AppColors.accentGold, child: child),
      ),
    ),
  );
}
