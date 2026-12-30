import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/core/utilities/validators.dart';

/// Each row: input(s) -> expected (null means valid).
void table<T>(
  String name,
  String? Function(T input) validator,
  List<(T, String?)> rows,
) {
  group(name, () {
    for (final (input, expected) in rows) {
      test('$input -> ${expected ?? 'valid'}', () {
        expect(validator(input), expected);
      });
    }
  });
}

void main() {
  const invalidEmail = 'Please enter a valid email address';
  table<String?>('validateEmail', Validators.validateEmail, [
    (null, 'Email is required'),
    ('', 'Email is required'),
    ('   ', 'Email is required'),
    ('demo@wisefox.test', null),
    ('  demo@wisefox.test  ', null),
    ('raja+budget@gmail.com', null),
    ('first.last@sub.example.co.uk', null),
    ('me@example.photography', null),
    ('me@example.technology', null),
    ('nope', invalidEmail),
    ('a@b', invalidEmail),
    ('a@b.c', invalidEmail),
    ('a..b@example.com', invalidEmail),
    ('.a@example.com', invalidEmail),
    ('a@-example.com', invalidEmail),
    ('a b@example.com', invalidEmail),
  ]);

  const invalidName = 'Please enter a valid name';
  table<String?>('validateName', Validators.validateName, [
    (null, 'Name is required'),
    ('', 'Name is required'),
    ('A', 'Name is too short'),
    ('Raja', null),
    ('Mary Jane', null),
    ("O'Brien", null),
    ('Jean-Luc', null),
    ('José', null),
    ('Zoë', null),
    ('Łukasz', null),
    ('Müller', null),
    ('محمد', null),
    ('राजा', null),
    ('李小龍', null),
    ('Владимир', null),
    ('Raja2', invalidName),
    ('-Raja', invalidName),
    ('Raja!', invalidName),
    ('x' * 101, 'Name is too long'),
  ]);

  const tooShort = 'Password must be at least 8 characters';
  table<String?>('validatePassword', Validators.validatePassword, [
    (null, 'Password is required'),
    ('', 'Password is required'),
    ('1234567', tooShort), // 7 chars
    ('12345678', null), // 8 chars
    ('password123', null),
    ('       ', tooShort), // 7 spaces, not trimmed to empty
    ('        ', null), // 8 spaces are a valid (if poor) password
    (' 123456 ', null), // 8 chars incl. spaces, not trimmed
    ('x' * 73, 'Password must be at most 72 characters'),
  ]);

  group('validateConfirmPassword', () {
    test('empty', () {
      expect(
        Validators.validateConfirmPassword('', 'abc12345'),
        'Please enter your password again',
      );
    });
    test('mismatch', () {
      expect(
        Validators.validateConfirmPassword('a', 'b'),
        'Passwords do not match',
      );
    });
    test('whitespace differences are not trimmed away', () {
      expect(
        Validators.validateConfirmPassword('abc12345 ', 'abc12345'),
        'Passwords do not match',
      );
    });
    test('match', () {
      expect(
        Validators.validateConfirmPassword('abc12345', 'abc12345'),
        isNull,
      );
    });
  });

  table<String?>('validateAmount', Validators.validateAmount, [
    (null, 'Amount is required'),
    ('', 'Amount is required'),
    ('100', null),
    ('100.5', null),
    ('100.50', null),
    ('0.01', null),
    ('.5', null),
    (' 42 ', null),
    ('999999999999.99', null),
    ('100.505', 'Use at most 2 decimal places'),
    ('0', 'Amount must be greater than 0'),
    ('0.00', 'Amount must be greater than 0'),
    ('-5', 'Amount must be greater than 0'),
    ('1000000000000', 'Amount is too large'),
    ('abc', 'Please enter a valid amount'),
    ('1e5', 'Please enter a valid amount'),
    ('1,000', 'Please enter a valid amount'),
    ('NaN', 'Please enter a valid amount'),
  ]);

  table<String?>('validateDescription', Validators.validateDescription, [
    (null, 'Description is required'),
    ('', 'Description is required'),
    ('   ', 'Description is required'),
    ('a', null),
    ('Groceries', null),
    ('x' * 120, null),
    ('  ${'x' * 120}  ', null),
    ('x' * 121, 'Description must be at most 120 characters'),
  ]);

  table<(String?, String?)>(
    'validateSavedAmount',
    (r) => Validators.validateSavedAmount(r.$1, r.$2),
    [
      ((null, '100'), 'Saved amount is required'),
      (('', '100'), 'Saved amount is required'),
      (('0', '100'), null),
      (('50.25', '100'), null),
      (('100', '100'), null),
      (('100.01', '100'), 'Saved amount cannot exceed the total amount'),
      (('-1', '100'), 'Saved amount cannot be negative'),
      (('1.234', '100'), 'Use at most 2 decimal places'),
      (('abc', '100'), 'Please enter a valid amount'),
      (('50', ''), null), // invalid total is reported by its own field
      (('50', 'abc'), null),
    ],
  );
}
