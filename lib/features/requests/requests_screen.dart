import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/borrow_request.dart';
import '../../providers.dart';
import '../../widgets/common.dart';
import '../../widgets/request_widgets.dart';

class RequestsScreen extends ConsumerWidget {
  const RequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authStateProvider).value?.uid ?? '';
    final received = ref.watch(receivedRequestsProvider);
    final sent = ref.watch(sentRequestsProvider);
    int waiting(List<BorrowRequest>? list) =>
        (list ?? const []).where((r) => r.needsActionFrom(uid) || r.hasUnreadFor(uid)).length;

    Tab tab(String label, int count) => Tab(text: count > 0 ? '$label ($count)' : label);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Requests'),
          bottom: TabBar(tabs: [
            tab('Received', waiting(received.value)),
            tab('Sent', waiting(sent.value)),
          ]),
        ),
        body: Column(children: [
          if (ref.watch(pushEnabledProvider).value == false) const _TurnOnNotifications(),
          Expanded(child: TabBarView(children: [
          _RequestList(
            async: received,
            uid: uid,
            emptyTitle: 'No requests yet',
            emptyMessage: 'When neighbours ask for your items, their requests appear here.',
            onRetry: () => ref.invalidate(receivedRequestsProvider),
          ),
          _RequestList(
            async: sent,
            uid: uid,
            emptyTitle: 'You haven\'t asked for anything yet',
            emptyMessage: 'Find something nearby and ask to borrow it.',
            onRetry: () => ref.invalidate(sentRequestsProvider),
          ),
        ])),
        ]),
      ),
    );
  }
}

class _TurnOnNotifications extends ConsumerWidget {
  const _TurnOnNotifications();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Card(
        color: theme.colorScheme.primaryContainer,
        child: ListTile(
          leading: const Icon(Icons.notifications_active_outlined),
          title: const Text('Know when someone replies'),
          subtitle: const Text('Get a notification for new requests and messages.'),
          trailing: TextButton(
            onPressed: () async {
              final uid = ref.read(authStateProvider).value?.uid;
              if (uid == null) return;
              final on = await ref.read(pushServiceProvider).enable(uid);
              ref.invalidate(pushEnabledProvider);
              if (!on && context.mounted) {
                showMessage(context, 'Notifications are blocked. Allow them in your phone or browser settings.');
              }
            },
            child: const Text('Turn on'),
          ),
        ),
      ),
    );
  }
}

class _RequestList extends StatelessWidget {
  const _RequestList({
    required this.async,
    required this.uid,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.onRetry,
  });

  final AsyncValue<List<BorrowRequest>> async;
  final String uid;
  final String emptyTitle;
  final String emptyMessage;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorView(message: friendlyError(e), onRetry: onRetry),
      data: (list) {
        if (list.isEmpty) {
          return EmptyState(icon: Icons.swap_horiz, title: emptyTitle, message: emptyMessage);
        }
        // Open requests first, each group newest first
        final sorted = [...list.where((r) => r.status.isOpen), ...list.where((r) => !r.status.isOpen)];
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: sorted.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, i) => _RequestTile(request: sorted[i], uid: uid),
        );
      },
    );
  }
}

class _RequestTile extends StatelessWidget {
  const _RequestTile({required this.request, required this.uid});
  final BorrowRequest request;
  final String uid;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = request;
    final highlight = r.needsActionFrom(uid) || r.hasUnreadFor(uid);
    final who = r.isOwner(uid) ? '${r.borrowerName} wants it' : 'From ${r.ownerName}';
    final when = r.isLend && r.startDay.isNotEmpty ? formatDayRange(r.startDay, r.endDay) : r.mode.badge;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/requests/${r.id}'),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: ItemPhoto(
                    url: r.itemPhoto.isEmpty ? null : r.itemPhoto,
                    category: r.itemCategory,
                    iconSize: 24,
                    width: 160,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.itemTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text('$who, $when', maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                    const SizedBox(height: 6),
                    RequestStatusChip(status: r.status),
                  ],
                ),
              ),
              if (highlight)
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: theme.colorScheme.primary, shape: BoxShape.circle),
                  child: Semantics(label: r.hasUnreadFor(uid) ? 'New message' : 'Needs your reply'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
