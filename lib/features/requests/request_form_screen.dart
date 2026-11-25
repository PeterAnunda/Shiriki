import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/booking.dart';
import '../../models/category.dart';
import '../../models/item.dart';
import '../../providers.dart';
import '../../widgets/common.dart';
import '../../widgets/request_widgets.dart';

/// Asking to borrow an item (with dates) or to take a free one.
class RequestFormScreen extends ConsumerWidget {
  const RequestFormScreen({super.key, required this.itemId});
  final String itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(itemProvider(itemId)).when(
          loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(message: friendlyError(e))),
          data: (item) => item == null || !item.isAvailable
              ? Scaffold(
                  appBar: AppBar(),
                  body: const EmptyState(
                    icon: Icons.block,
                    title: 'This item isn\'t available',
                    message: 'The owner may have paused or removed it.',
                  ),
                )
              : _RequestForm(item: item),
        );
  }
}

class _RequestForm extends ConsumerStatefulWidget {
  const _RequestForm({required this.item});
  final Item item;

  @override
  ConsumerState<_RequestForm> createState() => _RequestFormState();
}

class _RequestFormState extends ConsumerState<_RequestForm> {
  final _message = TextEditingController();
  DateTimeRange? _range;
  bool _sending = false;

  bool get _lend => widget.item.mode == ItemMode.lend;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _pickDates(List<DayRange> booked) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final bookedDays = {for (final r in booked) ...daysInRange(r.start, r.end)};
    final picked = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: today.add(const Duration(days: bookingHorizonDays)),
      initialDateRange: _range,
      helpText: 'When do you need it?',
      saveText: 'Done',
      selectableDayPredicate: (day, start, end) => !bookedDays.contains(dayKey(day)),
    );
    if (picked != null) setState(() => _range = picked);
  }

  Future<void> _send(List<DayRange> booked) async {
    final profile = ref.read(myProfileProvider).value;
    if (profile == null) return;
    String? start, end;
    if (_lend) {
      final range = _range;
      if (range == null) {
        showMessage(context, 'Pick the dates you need it.');
        return;
      }
      start = dayKey(range.start);
      end = dayKey(range.end);
      final problem = checkLendRange(start, end, booked, today: dayKey(DateTime.now()));
      if (problem != null) {
        showMessage(context, problem);
        return;
      }
    }
    if (_message.text.trim().length > 300) {
      showMessage(context, 'Keep the message under 300 characters.');
      return;
    }
    setState(() => _sending = true);
    try {
      final id = await ref.read(requestRepositoryProvider).create(
            item: widget.item,
            borrower: profile,
            startDay: start,
            endDay: end,
            message: _message.text,
          );
      if (!mounted) return;
      showMessage(context, 'Request sent to ${widget.item.ownerName}');
      context.pushReplacement('/requests/$id');
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        showMessage(context, friendlyError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.item;
    final booked = _lend ? (ref.watch(bookedRangesProvider(item.id)).value ?? const <DayRange>[]) : const <DayRange>[];
    final range = _range;

    return Scaffold(
      appBar: AppBar(title: Text(_lend ? 'Ask to borrow' : 'Ask for this item')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: ItemPhoto(
                      url: item.photoUrls.isEmpty ? null : item.photoUrls.first,
                      category: item.category,
                      iconSize: 22,
                      width: 120,
                    ),
                  ),
                ),
                title: Text(item.title),
                subtitle: Text('${item.mode.badge}, from ${item.ownerName}'),
              ),
            ),
            const SizedBox(height: 24),
            if (_lend) ...[
              Text('When do you need it?', style: theme.textTheme.titleSmall),
              const SizedBox(height: 4),
              Text('Up to $maxLendDays days.', style: theme.textTheme.bodySmall),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _sending ? null : () => _pickDates(booked),
                icon: const Icon(Icons.date_range),
                label: Text(range == null
                    ? 'Pick dates'
                    : '${formatDayRange(dayKey(range.start), dayKey(range.end))} '
                        '(${daySpan(dayKey(range.start), dayKey(range.end))} days)'),
              ),
              if (booked.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Already booked: ${describeBooked(booked)}',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ],
              const SizedBox(height: 24),
            ],
            TextField(
              controller: _message,
              maxLength: 300,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Message to ${item.ownerName} (optional)',
                hintText: _lend
                    ? 'What you need it for, and when you could pick it up'
                    : 'When you could pick it up',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${item.ownerName} will see your name and message, then accept or decline. '
              'You can chat to arrange the pickup.',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _sending ? null : () => _send(booked),
              child: Text(_sending ? 'Sending…' : 'Send request'),
            ),
          ],
        ),
      ),
    );
  }
}
