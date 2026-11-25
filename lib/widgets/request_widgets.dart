import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/booking.dart';
import '../models/borrow_request.dart';

/// "5 Dec", or "5 to 7 Dec", or "30 Nov to 2 Dec".
String formatDayRange(String start, String end) {
  final s = parseDay(start), e = parseDay(end);
  if (start == end) return DateFormat('d MMM').format(s);
  if (s.month == e.month && s.year == e.year) return '${s.day} to ${DateFormat('d MMM').format(e)}';
  return '${DateFormat('d MMM').format(s)} to ${DateFormat('d MMM').format(e)}';
}

String describeBooked(List<DayRange> ranges) =>
    ranges.take(4).map((r) => formatDayRange(r.start, r.end)).join(', ') + (ranges.length > 4 ? ', and more' : '');

class RequestStatusChip extends StatelessWidget {
  const RequestStatusChip({super.key, required this.status});
  final RequestStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) = switch (status) {
      RequestStatus.pending => (scheme.tertiaryContainer, scheme.onTertiaryContainer),
      RequestStatus.accepted || RequestStatus.active => (scheme.primaryContainer, scheme.onPrimaryContainer),
      RequestStatus.completed => (scheme.surfaceContainerHighest, scheme.onSurfaceVariant),
      RequestStatus.declined || RequestStatus.cancelled => (scheme.errorContainer, scheme.onErrorContainer),
    };
    return DecoratedBox(
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(status.label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
      ),
    );
  }
}
