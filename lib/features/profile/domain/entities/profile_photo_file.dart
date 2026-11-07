import 'dart:typed_data';

class ProfilePhotoFile {
  ProfilePhotoFile._(this.bytes, this.contentType, this.extension);

  static const maxBytes = 5 * 1024 * 1024;
  final Uint8List bytes;
  final String contentType;
  final String extension;

  factory ProfilePhotoFile.fromBytes(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const FormatException('Saiz foto mestilah tidak melebihi 5 MB.');
    }
    if (bytes.length >= 3 &&
        bytes[0] == 0xff &&
        bytes[1] == 0xd8 &&
        bytes[2] == 0xff) {
      return ProfilePhotoFile._(bytes, 'image/jpeg', 'jpg');
    }
    const png = [137, 80, 78, 71, 13, 10, 26, 10];
    if (bytes.length >= 8 &&
        List.generate(8, (i) => bytes[i] == png[i]).every((b) => b)) {
      return ProfilePhotoFile._(bytes, 'image/png', 'png');
    }
    if (bytes.length >= 12 &&
        String.fromCharCodes(bytes.take(4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
      return ProfilePhotoFile._(bytes, 'image/webp', 'webp');
    }
    throw const FormatException('Pilih foto JPG, PNG atau WebP.');
  }
}
