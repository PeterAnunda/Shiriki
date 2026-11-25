import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/geo.dart';
import '../../models/borrow_request.dart';
import '../../models/category.dart';
import '../../models/item.dart';
import '../../providers.dart';
import '../../core/booking.dart';
import '../../widgets/common.dart';
import '../../widgets/request_widgets.dart';
import '../../widgets/safety_menu.dart';

class ItemDetailScreen extends ConsumerWidget {
  const ItemDetailScreen({super.key, required this.itemId});
  final String itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemAsync = ref.watch(itemProvider(itemId));
    return itemAsync.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(message: friendlyError(e))),
      data: (item) {
        if (item == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.search_off,
              title: 'This item is gone',
              message: 'The owner may have removed it.',
            ),
          );
        }
        return _ItemDetail(item: item);
      },
    );
  }
}

class _ItemDetail extends ConsumerStatefulWidget {
  const _ItemDetail({required this.item});
  final Item item;

  @override
  ConsumerState<_ItemDetail> createState() => _ItemDetailState();
}

class _ItemDetailState extends ConsumerState<_ItemDetail> {
  int _page = 0;
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) showMessage(context, done);
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this item?'),
        content: const Text('It will be removed from Shiriki, with its photos. This can\'t be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep it')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(itemRepositoryProvider).delete(widget.item);
      if (!mounted) return;
      showMessage(context, 'Item deleted');
      context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showMessage(context, friendlyError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.item;
    final profile = ref.watch(myProfileProvider).value;
    final mine = profile?.uid == item.ownerId;
    final distance = profile == null || mine ? null : item.distanceFrom(profile.lat, profile.lng);

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (mine)
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(Icons.edit_outlined),
              onPressed: _busy ? null : () => context.push('/items/${item.id}/edit'),
            )
          else
            SafetyMenu(personId: item.ownerId, personName: item.ownerName, itemId: item.id),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          _photos(item),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ModeBadge(mode: item.mode),
                    const SizedBox(width: 8),
                    Icon(item.category.icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Text(item.category.label, style: theme.textTheme.bodySmall),
                    if (!item.isAvailable) ...[
                      const SizedBox(width: 8),
                      Chip(label: Text(item.status.label), visualDensity: VisualDensity.compact),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Text(item.title, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(
                  [
                    if (distance != null) formatDistance(distance),
                    item.areaName,
                    if (item.createdAt != null) 'Posted ${DateFormat('d MMM').format(item.createdAt!)}',
                  ].join(', '),
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                if (item.description.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(item.description, style: theme.textTheme.bodyLarge),
                ],
                const SizedBox(height: 24),
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Text(item.ownerName.isEmpty ? '?' : item.ownerName.characters.first.toUpperCase()),
                    ),
                    title: Text(mine ? 'You' : item.ownerName),
                    subtitle: Text(mine ? 'You posted this' : 'Shared by a neighbour in ${item.areaName}'),
                  ),
                ),
                const SizedBox(height: 24),
                if (item.mode == ItemMode.lend) _availability(item),
                if (mine) ..._ownerActions(item) else _askButton(item),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _ownerActions(Item item) {
    final itemRepo = ref.read(itemRepositoryProvider);
    return [
      if (item.status == ItemStatus.available)
        OutlinedButton.icon(
          onPressed: _busy
              ? null
              : () => _run(() => itemRepo.setStatus(item, ItemStatus.paused), 'Hidden from neighbours'),
          icon: const Icon(Icons.pause_circle_outline),
          label: const Text('Pause (hide it for now)'),
        )
      else
        FilledButton.icon(
          onPressed: _busy
              ? null
              : () => _run(() => itemRepo.setStatus(item, ItemStatus.available), 'Visible to neighbours again'),
          icon: const Icon(Icons.play_circle_outline),
          label: Text(item.status == ItemStatus.given ? 'List it again' : 'Make it available'),
        ),
      if (item.mode == ItemMode.give && item.status != ItemStatus.given) ...[
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed:
              _busy ? null : () => _run(() => itemRepo.setStatus(item, ItemStatus.given), 'Marked as given away'),
          icon: const Icon(Icons.volunteer_activism_outlined),
          label: const Text('Mark as given away'),
        ),
      ],
      const SizedBox(height: 12),
      TextButton.icon(
        onPressed: _busy ? null : _confirmDelete,
        icon: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
        label: Text('Delete item', style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ),
    ];
  }

  /// Booked dates and when the item is next free, from the merged booked ranges.
  Widget _availability(Item item) {
    final theme = Theme.of(context);
    final booked = ref.watch(bookedRangesProvider(item.id)).value;
    if (booked == null) return const SizedBox.shrink();
    final today = dayKey(DateTime.now());
    final next = nextFreeDay(today, booked);
    final text = booked.isEmpty
        ? 'Free on any day you pick.'
        : '${next == today ? 'Free today.' : 'Next free ${formatDayRange(next, next)}.'} '
            'Booked: ${describeBooked(booked)}.';
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.event_available_outlined, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }

  Widget _askButton(Item item) {
    if (ref.watch(blockedProvider).value?.contains(item.ownerId) ?? false) {
      return Text('You blocked ${item.ownerName}. Unblock them from the ⋮ menu to ask for this item.');
    }
    final existing = ref.watch(myOpenRequestProvider(item.id)).value;
    if (existing != null) {
      return OutlinedButton.icon(
        onPressed: () => context.push('/requests/${existing.id}'),
        icon: const Icon(Icons.forum_outlined),
        label: Text('View your request (${existing.status == RequestStatus.active ? 'you have it' : existing.status.label.toLowerCase()})'),
      );
    }
    if (!item.isAvailable) {
      return const Text('The owner has paused this item, so it can\'t be requested right now.');
    }
    return FilledButton.icon(
      onPressed: () => context.push('/items/${item.id}/request'),
      icon: Icon(item.mode == ItemMode.lend ? Icons.event_outlined : Icons.volunteer_activism_outlined),
      label: Text(item.mode == ItemMode.lend ? 'Ask to borrow' : 'Ask for it'),
    );
  }

  Widget _photos(Item item) {
    if (item.photoUrls.isEmpty) {
      return AspectRatio(aspectRatio: 4 / 3, child: ItemPhoto(url: null, category: item.category, iconSize: 72));
    }
    return AspectRatio(
      aspectRatio: 4 / 3,
      child: Stack(
        children: [
          PageView.builder(
            itemCount: item.photoUrls.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) => ItemPhoto(url: item.photoUrls[i], category: item.category, iconSize: 72, width: 1200),
          ),
          if (item.photoUrls.length > 1)
            Positioned(
              bottom: 12,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < item.photoUrls.length; i++)
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i == _page ? Colors.white : Colors.white54,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
