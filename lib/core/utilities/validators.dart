class Validators {
  static const int minPasswordLength = 8;
  static const int maxPasswordLength = 72;
  static const int maxNameLength = 100;
  static const int maxDescriptionLength = 120;

  /// Upper bound (exclusive) for money amounts; matches `numeric(14, 2)`.
  static const double maxAmount = 1e12;

  static final RegExp _nameRegExp = RegExp(
    r"^[\p{L}\p{M}][\p{L}\p{M}\s'’.-]*$",
    unicode: true,
  );

  static final RegExp _emailRegExp = RegExp(
    r"^[A-Za-z0-9!#$%&'*+/=?^_`{|}~-]+(\.[A-Za-z0-9!#$%&'*+/=?^_`{|}~-]+)*"
    r'@([A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?\.)+[A-Za-z]{2,63}$',
  );

  static final RegExp _amountRegExp = RegExp(r'^-?(\d+\.?\d*|\.\d+)$');

  // NAME VALIDATION
  static String? validateName(String? name) {
    final n = name?.trim() ?? '';
    if (n.isEmpty) {
      return 'Name is required';
    }
    if (n.runes.length < 2) {
      return 'Name is too short';
    }
    if (n.runes.length > maxNameLength) {
      return 'Name is too long';
    }
    if (!_nameRegExp.hasMatch(n)) {
      return 'Please enter a valid name';
    }
    return null;
  }

  // EMAIL VALIDATION
  static String? validateEmail(String? email) {
    final e = email?.trim() ?? '';
    if (e.isEmpty) {
      return 'Email is required';
    }
    if (e.length > 254 || !_emailRegExp.hasMatch(e)) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  // PASSWORD VALIDATION (never trimmed: spaces are valid password characters)
  static String? validatePassword(String? password) {
    final p = password ?? '';
    if (p.isEmpty) {
      return 'Password is required';
    }
    if (p.length < minPasswordLength) {
      return 'Password must be at least $minPasswordLength characters';
    }
    if (p.length > maxPasswordLength) {
      return 'Password must be at most $maxPasswordLength characters';
    }
    return null;
  }

  // CONFIRM PASSWORD VALIDATION (never trimmed)
  static String? validateConfirmPassword(
    String? confirmPassword,
    String? originalPassword,
  ) {
    final confirm = confirmPassword ?? '';
    final original = originalPassword ?? '';

    if (confirm.isEmpty) {
      return 'Please enter your password again';
    }
    if (confirm != original) {
      return 'Passwords do not match';
    }
    return null;
  }

  // AMOUNT VALIDATION (> 0, at most 2 decimals, below [maxAmount])
  static String? validateAmount(String? amount) {
    final a = amount?.trim() ?? '';
    if (a.isEmpty) {
      return 'Amount is required';
    }
    final error = _checkMoney(a);
    if (error != null) return error;
    if (double.parse(a) <= 0) {
      return 'Amount must be greater than 0';
    }
    return null;
  }

  // DESCRIPTION VALIDATION (1-120 characters after trimming)
  static String? validateDescription(String? description) {
    final d = description?.trim() ?? '';
    if (d.isEmpty) {
      return 'Description is required';
    }
    if (d.runes.length > maxDescriptionLength) {
      return 'Description must be at most $maxDescriptionLength characters';
    }
    return null;
  }

  // SAVED AMOUNT VALIDATION (0 <= saved <= total)
  static String? validateSavedAmount(String? saved, String? total) {
    final s = saved?.trim() ?? '';
    if (s.isEmpty) {
      return 'Saved amount is required';
    }
    final error = _checkMoney(s);
    if (error != null) return error;
    final savedValue = double.parse(s);
    if (savedValue < 0) {
      return 'Saved amount cannot be negative';
    }
    // An invalid total is reported by the total field's own validator.
    final t = total?.trim() ?? '';
    if (_checkMoney(t) == null && savedValue > double.parse(t)) {
      return 'Saved amount cannot exceed the total amount';
    }
    return null;
  }

  /// Format, precision and range checks shared by money fields. Returns null
  /// when [value] is a plain decimal with at most 2 decimals below
  /// [maxAmount] (sign is checked by the caller).
  static String? _checkMoney(String value) {
    if (!_amountRegExp.hasMatch(value)) {
      return 'Please enter a valid amount';
    }
    final dot = value.indexOf('.');
    if (dot != -1 && value.length - dot - 1 > 2) {
      return 'Use at most 2 decimal places';
    }
    if (double.parse(value).abs() >= maxAmount) {
      return 'Amount is too large';
    }
    return null;
  }
}
