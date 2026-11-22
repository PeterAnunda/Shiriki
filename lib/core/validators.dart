/// Input rules shared by forms and tests. They mirror the Firestore rules.
class Validators {
  Validators._();

  static const nameMin = 2, nameMax = 40;
  static const areaMin = 2, areaMax = 60;
  static const titleMin = 3, titleMax = 60;
  static const descriptionMax = 500;
  static const maxPhotos = 4;

  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Enter your email address';
    return _email.hasMatch(v) ? null : 'Enter a valid email, like amina@gmail.com';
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
