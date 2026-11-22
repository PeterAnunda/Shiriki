import 'package:flutter_test/flutter_test.dart';
import 'package:shiriki/core/validators.dart';

void main() {
  test('email', () {
    for (final ok in ['amina@gmail.com', ' brian.k@yahoo.co.ke ', 'a+b@shiriki.social']) {
      expect(Validators.email(ok), isNull, reason: ok);
    }
    for (final bad in ['', 'amina', 'amina@', 'amina@gmail', 'a b@gmail.com', '@gmail.com']) {
      expect(Validators.email(bad), isNotNull, reason: bad);
    }
  });

  test('title length limits match the Firestore rules', () {
    expect(Validators.title('ab'), isNotNull);
    expect(Validators.title('abc'), isNull);
    expect(Validators.title('x' * 60), isNull);
    expect(Validators.title('x' * 61), isNotNull);
    expect(Validators.title('   '), isNotNull);
  });

  test('description is optional but capped', () {
    expect(Validators.description(''), isNull);
    expect(Validators.description('x' * 500), isNull);
    expect(Validators.description('x' * 501), isNotNull);
  });

  test('names and areas', () {
    expect(Validators.displayName('A'), isNotNull);
    expect(Validators.displayName('Amina'), isNull);
    expect(Validators.areaName('Thika, Section 9'), isNull);
    expect(Validators.areaName(''), isNotNull);
  });
}
