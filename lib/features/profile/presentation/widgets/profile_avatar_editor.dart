import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/presentation/widgets/user_avatar.dart';

/// Controlled editor: choices remain a draft until the profile form is saved.
class ProfileAvatarEditor extends StatelessWidget {
  const ProfileAvatarEditor({
    required this.displayName,
    required this.avatarId,
    required this.expanded,
    required this.busy,
    required this.picking,
    required this.hasChanges,
    required this.onToggle,
    required this.onPickPhoto,
    required this.onRemovePhoto,
    required this.onAvatarSelected,
    this.photoPath,
    this.previewBytes,
    this.photoError,
    this.savingMessage,
    super.key,
  });

  final String displayName;
  final String avatarId;
  final String? photoPath;
  final Uint8List? previewBytes;
  final bool expanded;
  final bool busy;
  final bool picking;
  final bool hasChanges;
  final String? photoError;
  final String? savingMessage;
  final VoidCallback onToggle;
  final VoidCallback onPickPhoto;
  final VoidCallback onRemovePhoto;
  final ValueChanged<String> onAvatarSelected;

  bool get _hasPhoto => photoPath != null || previewBytes != null;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: AppSpacing.cardPadding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.extraLarge,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            key: const Key('edit-profile-identity'),
            children: [
              UserAvatar(
                key: const Key('edit-profile-current-avatar'),
                displayName: displayName,
                avatarId: avatarId,
                photoPath: photoPath,
                previewBytes: previewBytes,
                radius: 32,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName.trim().isEmpty
                          ? 'Nama paparan'
                          : displayName.trim(),
                      key: const Key('edit-profile-display-name'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium,
                    ),
                    Semantics(
                      expanded: expanded,
                      child: TextButton(
                        key: const Key('edit-profile-change-avatar'),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          alignment: Alignment.centerLeft,
                          minimumSize: const Size(0, 48),
                        ),
                        onPressed: busy ? null : onToggle,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Flexible(child: Text('Tukar avatar')),
                            const SizedBox(width: AppSpacing.xxs),
                            Icon(
                              expanded
                                  ? Icons.expand_less_rounded
                                  : Icons.expand_more_rounded,
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (expanded) ...[
            const SizedBox(height: AppSpacing.sm),
            const Divider(),
            const SizedBox(height: AppSpacing.md),
            Text('Foto profil', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'Pilih foto daripada galeri telefon.',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              key: const Key('profile-photo-upload'),
              onPressed: busy ? null : onPickPhoto,
              icon: picking
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add_photo_alternate_outlined),
              label: Text(
                picking ? 'Membuka galeri…' : 'Muat naik foto',
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'JPG, PNG atau WebP · maksimum 5 MB',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
            if (_hasPhoto)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('profile-photo-remove'),
                  onPressed: busy ? null : onRemovePhoto,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.error,
                    minimumSize: const Size(0, 48),
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, size: 20),
                  label: const Text('Buang foto'),
                ),
              ),
            if (photoError != null) ...[
              const SizedBox(height: AppSpacing.sm),
              ProfileEditorNotice(
                message: photoError!,
                isError: true,
                messageKey: const Key('profile-photo-error'),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Text('Pilihan avatar', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            LayoutBuilder(
              builder: (context, constraints) {
                final minWidth = MediaQuery.textScalerOf(context).scale(72);
                final columns =
                    constraints.maxWidth >= minWidth * 3 + AppSpacing.xs * 2
                    ? 3
                    : constraints.maxWidth >= minWidth * 2 + AppSpacing.xs
                    ? 2
                    : 1;
                final width =
                    (constraints.maxWidth - AppSpacing.xs * (columns - 1)) /
                    columns;
                return Wrap(
                  key: const Key('edit-profile-avatar-options'),
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final option in const {
                      'initials': 'Inisial',
                      'book': 'Buku',
                      'graduation': 'Graduasi',
                    }.entries)
                      SizedBox(
                        width: width,
                        child: _AvatarChoice(
                          avatarKey: Key('profile-avatar-${option.key}'),
                          displayName: displayName,
                          avatarId: option.key,
                          label: option.value,
                          selected: !_hasPhoto && avatarId == option.key,
                          onSelected: busy
                              ? null
                              : () => onAvatarSelected(option.key),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: AppColors.secondaryText,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Foto atau avatar akan dipaparkan pada ranking jika anda menyertainya.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                ),
              ],
            ),
            if (hasChanges || savingMessage != null) ...[
              const SizedBox(height: AppSpacing.md),
              ProfileEditorNotice(
                message: savingMessage ?? 'Perubahan belum disimpan',
                detail: savingMessage == null
                    ? 'Tekan Simpan Perubahan untuk mengesahkan pilihan anda.'
                    : null,
                loading: savingMessage != null,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _AvatarChoice extends StatelessWidget {
  const _AvatarChoice({
    required this.avatarKey,
    required this.displayName,
    required this.avatarId,
    required this.label,
    required this.selected,
    required this.onSelected,
  });
  final Key avatarKey;
  final String displayName;
  final String avatarId;
  final String label;
  final bool selected;
  final VoidCallback? onSelected;

  @override
  Widget build(BuildContext context) => Semantics(
    key: avatarKey,
    label: 'Avatar $label',
    button: true,
    selected: selected,
    enabled: onSelected != null,
    inMutuallyExclusiveGroup: true,
    onTap: onSelected,
    excludeSemantics: true,
    child: Material(
      color: selected ? AppColors.softBlue : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.large,
        side: BorderSide(
          color: selected ? AppColors.actionBlue : AppColors.border,
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: onSelected,
        borderRadius: AppRadius.large,
        excludeFromSemantics: true,
        child: Container(
          constraints: const BoxConstraints(minHeight: 104),
          padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.sm,
            horizontal: AppSpacing.xxs,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  UserAvatar(
                    displayName: displayName,
                    avatarId: avatarId,
                    radius: 20,
                  ),
                  if (selected)
                    const Positioned(
                      right: -4,
                      bottom: -4,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.actionBlue,
                          shape: BoxShape.circle,
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(2),
                          child: Icon(
                            Icons.check_rounded,
                            size: 14,
                            color: AppColors.textOnPrimary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: selected ? AppColors.primary : AppColors.primaryText,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class ProfileEditorNotice extends StatelessWidget {
  const ProfileEditorNotice({
    required this.message,
    this.detail,
    this.isError = false,
    this.loading = false,
    this.messageKey,
    super.key,
  });
  final String message;
  final String? detail;
  final bool isError;
  final bool loading;
  final Key? messageKey;

  @override
  Widget build(BuildContext context) {
    final color = isError ? AppColors.error : AppColors.primary;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: AppSpacing.cardPadding,
        decoration: BoxDecoration(
          color: isError ? AppColors.errorBackground : AppColors.softBlue,
          borderRadius: AppRadius.medium,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            loading
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    isError
                        ? Icons.error_outline_rounded
                        : Icons.info_outline_rounded,
                    color: color,
                    size: 18,
                  ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message,
                    key: messageKey,
                    style: Theme.of(
                      context,
                    ).textTheme.labelSmall?.copyWith(color: color),
                  ),
                  if (detail != null) ...[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      detail!,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: color),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
