import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/errors/error_reporter.dart';
import '../../../progress/domain/entities/user_profile_details.dart';
import '../../../progress/presentation/controllers/user_progress_controller.dart';
import '../../domain/entities/profile_photo_file.dart';
import '../../domain/repositories/profile_photo_repository.dart';
import '../providers/profile_photo_providers.dart';
import '../widgets/profile_avatar_editor.dart';
import '../widgets/profile_content_policy_dialog.dart';

class EditProfilePage extends ConsumerStatefulWidget {
  const EditProfilePage({super.key});

  @override
  ConsumerState<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends ConsumerState<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _school = TextEditingController();
  int? _stpmYear;
  UserProfileDetails? _initial;
  String _userId = '';
  String _email = '';
  String _avatarId = 'initials';
  String? _photoPath;
  ProfilePhotoFile? _pendingPhoto;
  String? _uploadedPhotoPath;
  ProfilePhotoRepository? _photoRepository;
  bool _picking = false;
  bool _uploadingPhoto = false;
  String? _photoError;
  bool _recoveredPhoto = false;
  bool get _busy => _saving || _picking || _confirmingContentPolicy;
  String _semester = 'Semester 1';
  String? _error;
  bool _loading = true;
  bool _saving = false;
  bool _allowExit = false;
  bool _confirmingExit = false;
  bool _showAvatarOptions = false;
  bool _acceptedContentPolicy = false;
  bool _confirmingContentPolicy = false;

  List<int> get _examYears {
    final currentYear = DateTime.now().year;
    return {
      for (var year = currentYear - 1; year <= currentYear + 5; year++)
        if (year >= 2000 && year <= 2100) year,
      if (_initial?.stpmYear case final int year) year,
    }.toList()..sort();
  }

  UserProfileDetails get _details => UserProfileDetails(
    displayName: _name.text,
    semesterLabel: _semester,
    avatarId: _avatarId,
    photoPath: _photoPath,
    school: _school.text,
    stpmYear: _stpmYear,
  );

  bool get _dirty =>
      _initial != null &&
      (_pendingPhoto != null || !_details.hasSameValues(_initial!));

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(userProgressControllerProvider.notifier).initialize();
      if (!mounted) return;
      final progress = ref.read(userProgressControllerProvider);
      if (progress.userId.isEmpty) throw StateError('Missing user');
      setState(() {
        _initial = progress.profileDetails;
        _userId = progress.userId;
        _email = progress.email;
        _name.text = progress.displayName;
        _school.text = progress.school ?? '';
        _stpmYear = progress.stpmYear;
        _avatarId = progress.avatarId;
        _photoPath = progress.photoPath;
        _semester = progress.semesterLabel;
        _loading = false;
      });
      if (!_recoveredPhoto) {
        _recoveredPhoto = true;
        try {
          final recovered = await ref
              .read(profilePhotoPickerProvider)
              .recover();
          if (mounted &&
              !_dirty &&
              !_picking &&
              recovered != null &&
              ref.read(userProgressControllerProvider).userId == _userId) {
            setState(() {
              _pendingPhoto = recovered;
              _photoPath = null;
            });
          }
        } catch (error, stackTrace) {
          reportError(error, stackTrace);
          // No recovered selection is also normal on unsupported platforms.
        }
      }
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Profil tidak dapat dimuatkan. Sila cuba semula.';
      });
    }
  }

  @override
  void dispose() {
    final staged = _uploadedPhotoPath;
    if (staged != null) unawaited(_removeUnused(staged));
    _name.dispose();
    _school.dispose();
    super.dispose();
  }

  Future<void> _leave() async {
    if (_busy || _confirmingExit) return;
    if (_dirty) {
      _confirmingExit = true;
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Buang perubahan?'),
          content: const Text('Perubahan profil anda belum disimpan.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Terus Edit'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Buang Perubahan'),
            ),
          ],
        ),
      );
      _confirmingExit = false;
      if (!mounted || discard != true) return;
    }
    _pop(false);
  }

  void _pop(bool saved) {
    setState(() => _allowExit = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop(saved);
    });
  }

  Future<void> _save() async {
    if (_busy || !_dirty || !_formKey.currentState!.validate()) return;
    if (_pendingPhoto != null && !_acceptedContentPolicy) {
      setState(() => _confirmingContentPolicy = true);
      _acceptedContentPolicy = await showProfileContentPolicyDialog(context);
      if (mounted) setState(() => _confirmingContentPolicy = false);
      if (!mounted || !_acceptedContentPolicy) return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _uploadingPhoto = _pendingPhoto != null && _uploadedPhotoPath == null;
      _photoError = null;
      _error = null;
    });
    String? error;
    try {
      if (_pendingPhoto != null && _uploadedPhotoPath == null) {
        _photoRepository ??= ref.read(profilePhotoRepositoryProvider);
        _uploadedPhotoPath = await _photoRepository!.upload(
          userId: _userId,
          photo: _pendingPhoto!,
        );
        if (!mounted) {
          await _removeUnused(_uploadedPhotoPath!);
          return;
        }
        setState(() {
          _photoPath = _uploadedPhotoPath;
          _uploadingPhoto = false;
        });
      }
      error = await ref
          .read(userProgressControllerProvider.notifier)
          .updateProfile(_details, expectedUserId: _userId);
    } catch (failure) {
      error = failure is FormatException
          ? failure.message
          : 'Foto tidak dapat dimuat naik. Semak sambungan Internet dan cuba semula.';
    }
    if (!mounted) return;
    if (error == null) {
      _uploadedPhotoPath = null;
      final oldPath = _initial?.photoPath;
      if (oldPath != null && oldPath != _photoPath) {
        _photoRepository ??= ref.read(profilePhotoRepositoryProvider);
        unawaited(_removeUnused(oldPath));
      }
      _pop(true);
    } else {
      setState(() {
        _saving = false;
        _uploadingPhoto = false;
        _error = error;
      });
    }
  }

  Future<void> _removeUnused(String path) async {
    try {
      await _photoRepository?.removeUnused(path);
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      // Cleanup must never roll back a saved profile; active photos are protected by RLS.
    }
  }

  Future<void> _pickPhoto() async {
    if (_busy) return;
    setState(() {
      _picking = true;
      _photoError = null;
      _error = null;
    });
    try {
      final photo = await ref.read(profilePhotoPickerProvider).pick();
      if (!mounted || photo == null) return;
      if (ref.read(userProgressControllerProvider).userId != _userId) {
        throw StateError('Session changed');
      }
      final staged = _uploadedPhotoPath;
      if (staged != null) unawaited(_removeUnused(staged));
      setState(() {
        _pendingPhoto = photo;
        _photoPath = null;
        _uploadedPhotoPath = null;
      });
    } catch (failure) {
      if (mounted) {
        setState(
          () => _photoError = failure is FormatException
              ? failure.message
              : 'Foto tidak dapat dibuka. Sila cuba pilih foto semula.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _useAvatar(String avatarId) {
    final staged = _uploadedPhotoPath;
    if (staged != null) unawaited(_removeUnused(staged));
    setState(() {
      _avatarId = avatarId;
      _photoError = null;
      _error = null;
      _photoPath = null;
      _pendingPhoto = null;
      _uploadedPhotoPath = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return PopScope<bool>(
      canPop: _allowExit || (!_dirty && !_busy),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Edit Profil'),
          leading: IconButton(
            tooltip: 'Kembali',
            onPressed: _busy ? null : _leave,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
        ),
        body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _initial == null
              ? Center(
                  child: Padding(
                    padding: AppSpacing.screenPadding,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!),
                        const SizedBox(height: AppSpacing.md),
                        FilledButton(
                          onPressed: _load,
                          child: const Text('Cuba Semula'),
                        ),
                      ],
                    ),
                  ),
                )
              : Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Form(
                      key: _formKey,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      onChanged: () => setState(() {}),
                      child: ListView(
                        padding: AppSpacing.screenPadding,
                        children: [
                          ProfileAvatarEditor(
                            displayName: _name.text,
                            avatarId: _avatarId,
                            photoPath: _photoPath,
                            previewBytes: _pendingPhoto?.bytes,
                            expanded: _showAvatarOptions,
                            busy: _busy,
                            picking: _picking,
                            photoError: _photoError,
                            hasChanges:
                                _pendingPhoto != null ||
                                _photoPath != _initial!.photoPath ||
                                _avatarId != _initial!.avatarId,
                            savingMessage: _saving
                                ? (_uploadingPhoto
                                      ? 'Memuat naik foto…'
                                      : 'Menyimpan perubahan…')
                                : null,
                            onToggle: () => setState(
                              () => _showAvatarOptions = !_showAvatarOptions,
                            ),
                            onPickPhoto: _pickPhoto,
                            onRemovePhoto: () => _useAvatar(_avatarId),
                            onAvatarSelected: _useAvatar,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Text('Maklumat asas', style: textTheme.titleMedium),
                          const SizedBox(height: AppSpacing.md),
                          TextFormField(
                            key: const Key('edit-profile-name'),
                            controller: _name,
                            enabled: !_busy,
                            maxLength: 30,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Nama paparan *',
                              helperText:
                                  'Nama yang dipaparkan pada profil anda.',
                              helperMaxLines: 2,
                              prefixIcon: Icon(Icons.person_outline_rounded),
                            ),
                            validator: (value) => UserProfileDetails(
                              displayName: value ?? '',
                              semesterLabel: _semester,
                            ).validationMessage,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          TextFormField(
                            initialValue: _email,
                            readOnly: true,
                            decoration: const InputDecoration(
                              labelText: 'E-mel akaun',
                              helperText:
                                  'E-mel ini digunakan untuk log masuk.',
                              helperMaxLines: 2,
                              prefixIcon: Icon(Icons.lock_outline_rounded),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          const Divider(),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            'Maklumat pengajian',
                            style: textTheme.titleMedium,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          DropdownButtonFormField<String>(
                            key: const Key('edit-profile-semester'),
                            initialValue: _semester,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Semester semasa *',
                            ),
                            items: [
                              for (final semester
                                  in UserProfileDetails.semesters)
                                DropdownMenuItem(
                                  value: semester,
                                  child: Text(semester),
                                ),
                            ],
                            onChanged: _busy
                                ? null
                                : (value) => setState(() => _semester = value!),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Maklumat profil sahaja. Pilihan ini tidak menukar '
                            'topik, kuiz, kemajuan atau sejarah pembelajaran anda.',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.secondaryText,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          TextFormField(
                            key: const Key('edit-profile-school'),
                            controller: _school,
                            enabled: !_busy,
                            maxLength: 120,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Sekolah / institusi (pilihan)',
                              prefixIcon: Icon(Icons.location_city_rounded),
                            ),
                            validator: (value) =>
                                (value?.trim().length ?? 0) > 120
                                ? 'Maksimum 120 aksara.'
                                : null,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          DropdownButtonFormField<int>(
                            key: const Key('edit-profile-year'),
                            initialValue: _stpmYear,
                            isExpanded: true,
                            menuMaxHeight: 320,
                            hint: const Text('Pilih tahun'),
                            decoration: const InputDecoration(
                              labelText: 'Tahun peperiksaan STPM (pilihan)',
                              prefixIcon: Icon(Icons.calendar_today_outlined),
                            ),
                            items: [
                              const DropdownMenuItem<int>(
                                child: Text('Pilih tahun'),
                              ),
                              for (final year in _examYears)
                                DropdownMenuItem(
                                  value: year,
                                  child: Text(year.toString()),
                                ),
                            ],
                            onChanged: _busy
                                ? null
                                : (value) => setState(() => _stpmYear = value),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          if (_error != null) ...[
                            ProfileEditorNotice(
                              message: _error!,
                              isError: true,
                              messageKey: const Key('edit-profile-error'),
                            ),
                            const SizedBox(height: AppSpacing.md),
                          ],
                          FilledButton(
                            key: const Key('edit-profile-save'),
                            onPressed: _busy || !_dirty ? null : _save,
                            style: _saving
                                ? FilledButton.styleFrom(
                                    disabledBackgroundColor: AppColors.softBlue,
                                    disabledForegroundColor: AppColors.primary,
                                  )
                                : null,
                            child: _saving
                                ? Semantics(
                                    liveRegion: true,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const SizedBox.square(
                                          dimension: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        Flexible(
                                          child: Text(
                                            _uploadingPhoto
                                                ? 'Memuat naik foto…'
                                                : 'Menyimpan perubahan…',
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : const Text('Simpan Perubahan'),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
