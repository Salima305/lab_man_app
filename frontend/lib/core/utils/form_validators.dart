import 'dart:convert';

import 'package:flutter/services.dart';

/// Shared form validation rules for LabFlow.
///
/// Every validator returns `null` when the value is valid, or a short
/// message to show under the field. Keeping them in one place means the
/// same field (for example a phone number) is checked the same way on
/// every screen.
///
/// These rules are at least as strict as the Go backend, so a form that
/// passes here is not rejected by the API for the same field.
class FormValidators {
  FormValidators._();

  // Letters from any language, combining marks, spaces, . ' and -
  static final RegExp _nameCharacters = RegExp(
    r"^[\p{L}\p{M} .'\-]+$",
    unicode: true,
  );
  static final RegExp _hasLetter = RegExp(r'\p{L}', unicode: true);

  // Indian mobile number: 10 digits starting with 6, 7, 8 or 9.
  static final RegExp _indianMobile = RegExp(r'^[6-9]\d{9}$');

  // Simple, practical email check: text@domain.tld with no spaces.
  static final RegExp _email = RegExp(
    r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?)+$",
  );

  // Up to 2 decimal places, no sign.
  static final RegExp _money = RegExp(r'^\d+(\.\d{1,2})?$');

  // Test codes such as CBC, 0003, CREA-DEMO01.
  static final RegExp _testCode = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_-]*$');

  /// A required text field with an optional length range.
  static String? requiredText(
    String? value, {
    required String field,
    int minLength = 1,
    int maxLength = 100,
  }) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Enter $field';
    if (text.length < minLength) {
      return '${_capitalise(field)} must be at least $minLength characters';
    }
    if (text.length > maxLength) {
      return '${_capitalise(field)} must be at most $maxLength characters';
    }
    return null;
  }

  /// A person's name: 2–100 characters, letters, spaces, . ' and - only.
  static String? personName(String? value, {String field = 'name'}) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Enter $field';
    if (name.length < 2) return 'Name must be at least 2 characters';
    if (name.length > 100) return 'Name must be at most 100 characters';
    if (!_nameCharacters.hasMatch(name) || !_hasLetter.hasMatch(name)) {
      return "Use letters, spaces, . ' or - only";
    }
    return null;
  }

  /// A display name (profile): 2–100 characters with at least one letter.
  /// Digits are allowed here because some existing accounts use them.
  static String? displayName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Enter your name';
    if (name.length < 2) return 'Name must be at least 2 characters';
    if (name.length > 100) return 'Name must be at most 100 characters';
    if (!_hasLetter.hasMatch(name)) return 'Name must contain letters';
    return null;
  }

  /// Patient age in whole years, 0–130 (same range as the backend).
  static String? age(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Enter age';
    final age = int.tryParse(text);
    if (age == null) return 'Age must be a whole number';
    if (age < 0 || age > 130) return 'Enter an age between 0 and 130';
    return null;
  }

  /// 10-digit Indian mobile number.
  static String? phone(String? value) {
    final phone = value?.trim() ?? '';
    if (phone.isEmpty) return 'Enter phone number';
    if (phone.length != 10) return 'Phone number must be 10 digits';
    if (!_indianMobile.hasMatch(phone)) {
      return 'Enter a valid mobile number (starts with 6–9)';
    }
    return null;
  }

  static String? email(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Enter email address';
    if (email.length > 254 || !_email.hasMatch(email)) {
      return 'Enter a valid email address';
    }
    return null;
  }

  /// Password for sign-in: only checks it is present and not too long.
  static String? loginPassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Enter your password';
    if (utf8.encode(password).length > 72) {
      return 'Password cannot exceed 72 characters';
    }
    return null;
  }

  /// Money amount with up to 2 decimals, between [min] and [max].
  static String? money(
    String? value, {
    required String field,
    double min = 0,
    double? max,
    bool allowZero = true,
  }) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Enter $field';
    if (!_money.hasMatch(text)) {
      return 'Enter a valid amount (up to 2 decimals)';
    }
    final amount = double.parse(text);
    if (!allowZero && amount == 0) {
      return '${_capitalise(field)} must be more than 0';
    }
    if (amount < min) return '${_capitalise(field)} cannot be negative';
    if (max != null && amount > max) {
      return '${_capitalise(field)} cannot exceed ₹ ${max.toStringAsFixed(2)}';
    }
    return null;
  }

  static String? testCode(String? value) {
    final code = value?.trim() ?? '';
    if (code.isEmpty) return 'Enter test code';
    if (code.length > 20) return 'Test code must be at most 20 characters';
    if (!_testCode.hasMatch(code)) {
      return 'Use letters, numbers, - or _ only';
    }
    return null;
  }

  /// A decimal number (may be negative), used for reference ranges.
  static String? decimal(String? value, {String field = 'a number'}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Enter $field';
    final number = double.tryParse(text);
    if (number == null || !number.isFinite) return 'Enter a valid number';
    return null;
  }

  static String _capitalise(String text) =>
      text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
}

/// Input formatters that stop invalid characters being typed at all.
class InputRules {
  InputRules._();

  static final List<TextInputFormatter> phone = [
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(10),
  ];

  static final List<TextInputFormatter> age = [
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(3),
  ];

  static final List<TextInputFormatter> money = [
    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
    LengthLimitingTextInputFormatter(9),
  ];

  static final List<TextInputFormatter> personName = [
    FilteringTextInputFormatter.allow(
      RegExp(r"[\p{L}\p{M} .'\-]", unicode: true),
    ),
    LengthLimitingTextInputFormatter(100),
  ];

  static final List<TextInputFormatter> testCode = [
    FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9_-]')),
    LengthLimitingTextInputFormatter(20),
  ];

  static final List<TextInputFormatter> signedDecimal = [
    FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d*')),
    LengthLimitingTextInputFormatter(12),
  ];
}
