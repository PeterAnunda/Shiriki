import 'package:flutter_test/flutter_test.dart';
import 'package:shiriki/core/validators.dart';

void main() {
  group('normalizePhone', () {
    test('reads the common Kenyan formats', () {
      for (final input in ['0712345678', '0712 345 678', '712345678', '254712345678', '+254 712 345 678']) {
        expect(Validators.normalizePhone(input), '+254712345678', reason: input);
      }
      expect(Validators.normalizePhone('0110123456'), '+254110123456');
    });

    test('accepts other countries with a + prefix', () {
      expect(Validators.normalizePhone('+256 772 123456'), '+256772123456');
    });

    test('rejects numbers it cannot read', () {
      for (final input in ['', '12345', '0812345678', '+2547123', 'abc', '07123456789']) {
        expect(Validators.normalizePhone(input), isNull, reason: input);
      }
    });
  });

  test('smsCode needs exactly six digits', () {
    expect(Validators.smsCode('123456'), isNull);
    expect(Validators.smsCode('12345'), isNotNull);
    expect(Validators.smsCode('12a456'), isNotNull);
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
