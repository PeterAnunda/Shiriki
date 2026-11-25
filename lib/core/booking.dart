/// Booking dates as day keys ("2026-12-05") and the interval logic around them.
///
/// Booked days are stored one document per day, which makes clashes impossible to
/// write. For display and checks, the app turns those days back into sorted,
/// merged ranges.
library;

const maxLendDays = 14;
const bookingHorizonDays = 90;

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Midnight UTC for a day key. UTC avoids daylight-saving gaps when counting days.
DateTime parseDay(String key) {
  final parts = key.split('-');
  return DateTime.utc(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
}

DateTime dateOnly(DateTime d) => DateTime.utc(d.year, d.month, d.day);

/// Every day from [start] to [end], inclusive.
List<String> daysInRange(String start, String end) {
  final out = <String>[];
  var d = parseDay(start);
  final last = parseDay(end);
  while (!d.isAfter(last)) {
    out.add(dayKey(d));
    d = d.add(const Duration(days: 1));
  }
  return out;
}

int daySpan(String start, String end) => parseDay(end).difference(parseDay(start)).inDays + 1;

class DayRange {
  const DayRange(this.start, this.end);
  final String start;
  final String end;

  int get length => daySpan(start, end);

  @override
  bool operator ==(Object other) => other is DayRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => start == end ? start : '$start to $end';
}

/// Sorts booked days and merges consecutive ones into ranges.
/// O(n log n) for the sort, then a single pass.
List<DayRange> mergeDays(Iterable<String> days) {
  final sorted = days.toSet().toList()..sort();
  final ranges = <DayRange>[];
  for (final d in sorted) {
    if (ranges.isNotEmpty) {
      final last = ranges.last;
      if (parseDay(d).difference(parseDay(last.end)).inDays == 1) {
        ranges[ranges.length - 1] = DayRange(last.start, d);
        continue;
      }
    }
    ranges.add(DayRange(d, d));
  }
  return ranges;
}

/// Whether [start]..[end] overlaps any of the merged, sorted [booked] ranges.
/// Binary search finds the last range starting on or before [end]; only it can overlap
/// without an earlier one also starting before [start].
bool overlapsAny(String start, String end, List<DayRange> booked) {
  var lo = 0, hi = booked.length - 1, found = -1;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    if (booked[mid].start.compareTo(end) <= 0) {
      found = mid;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  return found >= 0 && booked[found].end.compareTo(start) >= 0;
}

/// The first day on or after [from] that isn't booked.
String nextFreeDay(String from, List<DayRange> booked) {
  var day = from;
  for (final r in booked) {
    if (r.end.compareTo(day) < 0) continue;
    if (r.start.compareTo(day) > 0) break;
    day = dayKey(parseDay(r.end).add(const Duration(days: 1)));
  }
  return day;
}

/// Why a lending range can't be requested, or null if it can.
String? checkLendRange(String start, String end, List<DayRange> booked, {required String today}) {
  if (start.compareTo(end) > 0) return 'The return date must be after the start date.';
  if (start.compareTo(today) < 0) return 'Pick dates from today onwards.';
  if (daySpan(start, end) > maxLendDays) return 'You can borrow for up to $maxLendDays days at a time.';
  if (daySpan(today, start) > bookingHorizonDays) return 'Pick a start date within the next $bookingHorizonDays days.';
  if (overlapsAny(start, end, booked)) return 'Some of those days are already booked. Pick other dates.';
  return null;
}
