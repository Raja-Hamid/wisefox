import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/core/utilities/validators.dart';

void main() {
  group('Validators', () {
    test('validateEmail', () {
      expect(Validators.validateEmail(''), 'Email is required');
      expect(Validators.validateEmail('nope'), isNotNull);
      expect(Validators.validateEmail('demo@wisefox.test'), isNull);
    });

    test('validatePassword', () {
      expect(Validators.validatePassword(''), 'Password is required');
      expect(Validators.validatePassword('12345'), isNotNull);
      expect(Validators.validatePassword('password123'), isNull);
    });

    test('validateConfirmPassword', () {
      expect(Validators.validateConfirmPassword('a', 'b'), isNotNull);
      expect(Validators.validateConfirmPassword('abc123', 'abc123'), isNull);
    });
  });
}
