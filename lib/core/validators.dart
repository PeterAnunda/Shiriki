/// Input rules shared by forms and tests. They mirror the Firestore rules.
class Validators {
  Validators._();

  static const nameMin = 2, nameMax = 40;
  static const areaMin = 2, areaMax = 60;
  static const titleMin = 3, titleMax = 60;
  static const descriptionMax = 500;
  static const maxPhotos = 4;

  /// Turns the ways Kenyans write phone numbers into E.164, e.g. +254712345678.
  /// Numbers from other countries must start with + and their country code.
  /// Returns null when the number can't be read.
  static String? normalizePhone(String input) {
    final digits = input.replaceAll(RegExp(r'[\s\-().]'), '');
    if (digits.startsWith('+')) {
      final rest = digits.substring(1);
      if (!RegExp(r'^\d{8,15}$').hasMatch(rest)) return null;
      if (rest.startsWith('254') && !_validKenyanLocal(rest.substring(3))) return null;
      return '+$rest';
    }
    if (!RegExp(r'^\d+$').hasMatch(digits)) return null;
    String? local;
    if (digits.startsWith('254')) {
      local = digits.substring(3);
    } else if (digits.startsWith('0')) {
      local = digits.substring(1);
    } else {
      local = digits;
    }
    return _validKenyanLocal(local) ? '+254$local' : null;
  }

  // Kenyan mobile numbers: 9 digits starting with 7 or 1 (e.g. 712 345 678, 110 123 456)
  static bool _validKenyanLocal(String local) => RegExp(r'^[71]\d{8}$').hasMatch(local);

  static String? phone(String? value) {
    if (value == null || value.trim().isEmpty) return 'Enter your phone number';
    return normalizePhone(value) == null ? 'Enter a valid number, like 0712 345 678' : null;
  }

  static String? smsCode(String? value) {
    final v = value?.trim() ?? '';
    return RegExp(r'^\d{6}$').hasMatch(v) ? null : 'Enter the 6-digit code';
  }

  static String? displayName(String? value) =>
      _length(value, nameMin, nameMax, 'Enter your name', 'Name');

  static String? areaName(String? value) =>
      _length(value, areaMin, areaMax, 'Enter your area, like "Thika, Section 9"', 'Area');

  static String? title(String? value) =>
      _length(value, titleMin, titleMax, 'Give your item a title', 'Title');

  static String? description(String? value) {
    final v = value?.trim() ?? '';
    return v.length > descriptionMax ? 'Keep the description under $descriptionMax characters' : null;
  }

  static String? _length(String? value, int min, int max, String empty, String label) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return empty;
    if (v.length < min) return '$label needs at least $min characters';
    if (v.length > max) return '$label can be at most $max characters';
    return null;
  }
}
