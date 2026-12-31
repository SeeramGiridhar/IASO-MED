import 'package:flutter_test/flutter_test.dart';
import 'package:iaso_med_mobile/features/auth/auth_service.dart';

void main() {
  group('Auth validators', () {
    test('validateEmail rejects empty and invalid emails', () {
      expect(validateEmail(''), isNotNull);
      expect(validateEmail('not-an-email'), isNotNull);
      expect(validateEmail('user@domain'), isNotNull);
      expect(validateEmail('patient@iasomed.com'), isNull);
    });

    test('validatePassword enforces minimum 6 characters', () {
      expect(validatePassword(''), isNotNull);
      expect(validatePassword('12345'), isNotNull);
      expect(validatePassword('123456'), isNull);
    });
  });
}
