/// Only user-editable profile fields. Learning records are never part of a save.
class UserProfileDetails {
  const UserProfileDetails({
    required this.displayName,
    required this.semesterLabel,
    this.avatarId = 'initials',
    this.photoPath,
    this.school,
    this.stpmYear,
  });

  static const avatarIds = ['initials', 'book', 'graduation'];
  static const semesters = ['Semester 1', 'Semester 2', 'Semester 3'];

  final String displayName;
  final String semesterLabel;
  final String avatarId;
  final String? photoPath;
  final String? school;
  final int? stpmYear;

  UserProfileDetails get normalized => UserProfileDetails(
    displayName: displayName.trim().replaceAll(RegExp(r'\s+'), ' '),
    semesterLabel: semesterLabel,
    avatarId: avatarId,
    photoPath: photoPath,
    school: school == null || school!.trim().isEmpty ? null : school!.trim(),
    stpmYear: stpmYear,
  );

  String? get validationMessage {
    final value = normalized;
    if (value.displayName.length < 2 || value.displayName.length > 30) {
      return 'Nama paparan mestilah antara 2 hingga 30 aksara.';
    }
    if (photoPath != null &&
        !RegExp(r'^[a-f0-9]{32}\.(jpg|png|webp)$').hasMatch(photoPath!)) {
      return 'Foto profil tidak sah. Sila pilih foto semula.';
    }
    if (!avatarIds.contains(avatarId)) return 'Pilihan avatar tidak sah.';
    if (!semesters.contains(semesterLabel)) {
      return 'Pilihan semester tidak sah.';
    }
    if ((value.school?.length ?? 0) > 120) {
      return 'Nama sekolah tidak boleh melebihi 120 aksara.';
    }
    if (stpmYear != null && (stpmYear! < 2000 || stpmYear! > 2100)) {
      return 'Tahun STPM mestilah antara 2000 hingga 2100.';
    }
    return null;
  }

  Map<String, Object?> toDatabaseJson() => {
    'display_name': normalized.displayName,
    'avatar_id': avatarId,
    'photo_path': photoPath,
    'semester_label': semesterLabel,
    'school': normalized.school,
    'stpm_year': stpmYear,
  };

  bool hasSameValues(UserProfileDetails other) {
    final a = normalized;
    final b = other.normalized;
    return a.displayName == b.displayName &&
        a.avatarId == b.avatarId &&
        a.photoPath == b.photoPath &&
        a.semesterLabel == b.semesterLabel &&
        a.school == b.school &&
        a.stpmYear == b.stpmYear;
  }
}
