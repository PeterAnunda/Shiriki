import 'package:flutter_test/flutter_test.dart';
import 'package:shiriki/core/booking.dart';

void main() {
  test('dayKey pads months and days', () {
    expect(dayKey(DateTime(2026, 3, 7)), '2026-03-07');
  });

  test('daysInRange includes both ends and crosses months', () {
    expect(daysInRange('2026-11-29', '2026-12-02'), ['2026-11-29', '2026-11-30', '2026-12-01', '2026-12-02']);
    expect(daysInRange('2026-12-05', '2026-12-05'), ['2026-12-05']);
    expect(daySpan('2026-12-01', '2026-12-14'), 14);
  });

  group('mergeDays', () {
    test('merges consecutive days and sorts', () {
      expect(mergeDays(['2026-12-07', '2026-12-05', '2026-12-06', '2026-12-10', '2026-12-31', '2027-01-01']), [
        const DayRange('2026-12-05', '2026-12-07'),
        const DayRange('2026-12-10', '2026-12-10'),
        const DayRange('2026-12-31', '2027-01-01'),
      ]);
    });

    test('ignores duplicates and handles empty input', () {
      expect(mergeDays(['2026-12-05', '2026-12-05']), [const DayRange('2026-12-05', '2026-12-05')]);
      expect(mergeDays(const []), isEmpty);
    });
  });

  group('overlapsAny', () {
    final booked = mergeDays(['2026-12-05', '2026-12-06', '2026-12-07', '2026-12-10', '2026-12-20', '2026-12-21']);

    test('finds overlaps at the edges and inside', () {
      expect(overlapsAny('2026-12-01', '2026-12-05', booked), isTrue);
      expect(overlapsAny('2026-12-07', '2026-12-08', booked), isTrue);
      expect(overlapsAny('2026-12-06', '2026-12-06', booked), isTrue);
      expect(overlapsAny('2026-12-01', '2026-12-31', booked), isTrue);
    });

    test('allows gaps between bookings', () {
      expect(overlapsAny('2026-12-08', '2026-12-09', booked), isFalse);
      expect(overlapsAny('2026-12-11', '2026-12-19', booked), isFalse);
      expect(overlapsAny('2026-12-22', '2026-12-30', booked), isFalse);
      expect(overlapsAny('2026-12-01', '2026-12-04', booked), isFalse);
      expect(overlapsAny('2026-12-01', '2026-12-04', const []), isFalse);
    });

    test('agrees with a brute-force check', () {
      final days = {for (final r in booked) ...daysInRange(r.start, r.end)};
      final all = daysInRange('2026-11-25', '2026-12-28');
      for (var i = 0; i < all.length; i++) {
        for (var j = i; j < all.length && j < i + 14; j++) {
          final expected = daysInRange(all[i], all[j]).any(days.contains);
          expect(overlapsAny(all[i], all[j], booked), expected, reason: '${all[i]}..${all[j]}');
        }
      }
    });
  });

  test('nextFreeDay skips over consecutive bookings', () {
    final booked = mergeDays(['2026-12-05', '2026-12-06', '2026-12-08']);
    expect(nextFreeDay('2026-12-01', booked), '2026-12-01');
    expect(nextFreeDay('2026-12-05', booked), '2026-12-07');
    expect(nextFreeDay('2026-12-08', booked), '2026-12-09');
    expect(nextFreeDay('2026-12-05', mergeDays(['2026-12-05', '2026-12-06', '2026-12-07'])), '2026-12-08');
  });

  group('checkLendRange', () {
    const today = '2026-12-01';
    final booked = mergeDays(['2026-12-10']);

    test('accepts a valid range', () {
      expect(checkLendRange('2026-12-02', '2026-12-05', booked, today: today), isNull);
      expect(checkLendRange('2026-12-01', '2026-12-01', booked, today: today), isNull);
    });

    test('explains what is wrong', () {
      expect(checkLendRange('2026-12-05', '2026-12-02', booked, today: today), contains('after'));
      expect(checkLendRange('2026-11-30', '2026-12-02', booked, today: today), contains('today'));
      expect(checkLendRange('2026-12-11', '2026-12-25', booked, today: today), contains('14 days'));
      expect(checkLendRange('2026-12-08', '2026-12-11', booked, today: today), contains('already booked'));
      expect(checkLendRange('2027-04-01', '2027-04-02', booked, today: today), contains('90 days'));
    });
  });
}
