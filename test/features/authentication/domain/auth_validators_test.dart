import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/validators/auth_validators.dart';

void main() {
  group('new passwords (sign-up)', () {
    test('need at least 8 characters', () {
      expect(AuthValidators.newPassword(''), 'Sila masukkan kata laluan.');
      expect(
        AuthValidators.newPassword('1234567'),
        'Kata laluan mestilah sekurang-kurangnya 8 aksara.',
      );
      expect(AuthValidators.newPassword('12345678'), isNull);
    });
  });

  group('sign-in passwords', () {
    test('still accept older 6-7 character passwords', () {
      expect(AuthValidators.password('123456'), isNull);
      expect(AuthValidators.password('1234567'), isNull);
      expect(AuthValidators.password('12345'), isNotNull);
    });
  });
}
