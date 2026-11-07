import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../../domain/entities/profile_photo_file.dart';

class ProfilePhotoPicker {
  ProfilePhotoPicker({ImagePicker? picker}) : _picker = picker ?? ImagePicker();
  final ImagePicker _picker;

  Future<ProfilePhotoFile?> pick() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
      requestFullMetadata: false,
    );
    return file == null ? null : _read(file);
  }

  /// Android may recreate the activity while the system photo picker is open.
  Future<ProfilePhotoFile?> recover() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    final lost = await _picker.retrieveLostData();
    if (lost.isEmpty) return null;
    if (lost.exception != null) throw lost.exception!;
    final files = lost.files;
    return files == null || files.isEmpty ? null : _read(files.first);
  }

  Future<ProfilePhotoFile> _read(XFile file) async {
    if (await file.length() > ProfilePhotoFile.maxBytes) {
      throw const FormatException('Saiz foto mestilah tidak melebihi 5 MB.');
    }
    final photo = ProfilePhotoFile.fromBytes(await file.readAsBytes());
    // Confirm that the selected image can actually be decoded before upload.
    final codec = await ui.instantiateImageCodec(photo.bytes, targetWidth: 32);
    try {
      final frame = await codec.getNextFrame();
      frame.image.dispose();
    } finally {
      codec.dispose();
    }
    return photo;
  }
}
