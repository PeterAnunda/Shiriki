import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/request_repository.dart';
import '../../models/borrow_request.dart';
import '../../providers.dart';
import '../../widgets/common.dart';
import '../../widgets/request_widgets.dart';
import '../../widgets/safety_menu.dart';

/// One request: its status, the actions available, and the chat between owner and borrower.
class RequestScreen extends ConsumerWidget {
  const RequestScreen({super.key, required this.requestId});
  final String requestId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(requestProvider(requestId)).when(
          loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(message: friendlyError(e))),
          data: (r) => r == null
              ? Scaffold(
                  appBar: AppBar(),
                  body: const EmptyState(icon: Icons.search_off, title: 'Request not found', message: ''),
                )
              : _RequestView(request: r),
        );
  }
}

class _RequestView extends ConsumerStatefulWidget {
  const _RequestView({required this.request});
  final BorrowRequest request;

  @override
  ConsumerState<_RequestView> createState() => _RequestViewState();
}

class _RequestViewState extends ConsumerState<_RequestView> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  int _shownMessages = -1;
  bool _busy = false;
  bool _sending = false;
  DateTime? _markedFor;

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Scrolls to the newest message when the screen opens and when messages arrive.
  void _followNewMessages(int count) {
    if (count == _shownMessages) return;
    final first = _shownMessages < 0;
    _shownMessages = count;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (first) {
        _scroll.jumpTo(end);
      } else {
        _scroll.animateTo(end, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  String get _uid => ref.read(authStateProvider).value?.uid ?? '';

  /// Records that this person has seen the latest message (once per new message).
  void _markSeenIfNeeded(BorrowRequest r, String uid) {
    final last = r.lastMessageAt;
    if (!r.hasUnreadFor(uid) || last == null || _markedFor == last) return;
    _markedFor = last;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(requestRepositoryProvider).markSeen(r, uid).catchError((_) {});
    });
  }

  Future<void> _act(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) showMessage(context, done);
    } on BookingClashException catch (e) {
      if (mounted) showMessage(context, e.toString());
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String title, String body, String yes) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Go back')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(yes)),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    if (text.length > 1000) {
      showMessage(context, 'Messages can be up to 1000 characters.');
      return;
    }
    setState(() => _sending = true);
    try {
      await ref.read(requestRepositoryProvider).send(requestId: widget.request.id, senderId: _uid, text: text);
      _text.clear();
    } catch (e) {
      if (!mounted) return;
      final blocked = e.toString().contains('permission-denied');
      showMessage(context, blocked ? 'Your message wasn\'t sent. This person may have blocked you.' : friendlyError(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final uid = ref.watch(authStateProvider).value?.uid ?? '';
    final messages = ref.watch(messagesProvider(r.id)).value ?? const <ChatMessage>[];
    _markSeenIfNeeded(r, uid);
    _followNewMessages(messages.length);
    final otherId = r.isOwner(uid) ? r.borrowerId : r.ownerId;
    final iBlocked = ref.watch(blockedProvider).value?.contains(otherId) ?? false;

    // Summary first, then the borrower's opening message, then the chat
    final children = <Widget>[
      _Summary(request: r, uid: uid, actions: _actions(r, uid)),
      if (r.message.isNotEmpty)
        _Bubble(
          message: ChatMessage(id: 'opening', senderId: r.borrowerId, text: r.message, createdAt: r.createdAt),
          mine: r.borrowerId == uid,
        ),
      for (final m in messages) _Bubble(message: m, mine: m.senderId == uid),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(r.otherName(uid)),
        actions: [
          SafetyMenu(personId: r.isOwner(uid) ? r.borrowerId : r.ownerId, personName: r.otherName(uid)),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                children: children,
              ),
            ),
            if (iBlocked)
              _note(context, 'You blocked ${r.otherName(uid)}, so you can\'t message each other.')
            else if (r.status.isOpen)
              _composer()
            else
              _note(context, 'This request is closed, so the chat is read-only.'),
          ],
        ),
      ),
    );
  }

  List<Widget> _actions(BorrowRequest r, String uid) {
    final repo = ref.read(requestRepositoryProvider);
    final owner = r.isOwner(uid);
    Widget primary(String label, VoidCallback onPressed) =>
        FilledButton(onPressed: _busy ? null : onPressed, child: Text(label));
    Widget secondary(String label, VoidCallback onPressed) =>
        OutlinedButton(onPressed: _busy ? null : onPressed, child: Text(label));

    Future<void> decline() async {
      final booked = r.status == RequestStatus.accepted && r.isLend;
      if (await _confirm(
        'Decline this request?',
        booked ? 'The booked dates will be freed for others.' : '${r.borrowerName} will see that you declined.',
        'Decline',
      )) {
        await _act(() => repo.decline(r), 'Request declined');
      }
    }

    Future<void> cancel() async {
      if (await _confirm('Cancel your request?', '${r.ownerName} will see that you cancelled.', 'Cancel request')) {
        await _act(() => repo.cancel(r), 'Request cancelled');
      }
    }

    if (owner) {
      switch (r.status) {
        case RequestStatus.pending:
          return [
            primary('Accept', () => _act(() => repo.accept(r), 'Accepted. Arrange the pickup in the chat.')),
            secondary('Decline', decline),
          ];
        case RequestStatus.accepted:
          return [
            if (r.isLend)
              primary('Mark as handed over', () => _act(() => repo.markHandedOver(r), 'Marked as handed over'))
            else
              primary('Mark as given', () => _act(() => repo.complete(r), 'Marked as given away')),
            secondary('Decline', decline),
          ];
        case RequestStatus.active:
          return [primary('Mark as returned', () => _act(() => repo.complete(r), 'Marked as returned'))];
        default:
          return const [];
      }
    }
    if (r.status == RequestStatus.pending || r.status == RequestStatus.accepted) {
      return [secondary('Cancel request', cancel)];
    }
    return const [];
  }

  Widget _composer() {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _text,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'Message', isDense: true),
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Send',
              onPressed: _sending ? null : _send,
              icon: const Icon(Icons.send),
            ),
          ],
        ),
      ),
    );
  }

  Widget _note(BuildContext context, String text) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        textAlign: TextAlign.center,
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.request, required this.uid, required this.actions});
  final BorrowRequest request;
  final String uid;
  final List<Widget> actions;

  String _explain() {
    final r = request;
    final owner = r.isOwner(uid);
    final dates = r.isLend && r.startDay.isNotEmpty ? formatDayRange(r.startDay, r.endDay) : '';
    switch (r.status) {
      case RequestStatus.pending:
        if (!owner) return 'Waiting for ${r.ownerName} to reply.';
        return r.isLend ? '${r.borrowerName} would like to borrow this for $dates.' : '${r.borrowerName} would like this.';
      case RequestStatus.accepted:
        return owner
            ? 'You accepted. Use the chat to agree when and where to hand it over.'
            : '${r.ownerName} accepted. Use the chat to agree when and where to collect it.';
      case RequestStatus.active:
        return owner
            ? '${r.borrowerName} has it until ${formatDayRange(r.endDay, r.endDay)}. Mark it returned when you get it back.'
            : 'Please return it by ${formatDayRange(r.endDay, r.endDay)}.';
      case RequestStatus.completed:
        return r.isLend ? 'Returned. Thanks for sharing.' : 'Given away. Thanks for sharing.';
      case RequestStatus.declined:
        return owner ? 'You declined this request.' : '${r.ownerName} declined this request.';
      case RequestStatus.cancelled:
        return owner ? '${r.borrowerName} cancelled this request.' : 'You cancelled this request.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = request;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => context.push('/items/${r.itemId}'),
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
                          Text(r.itemTitle, style: theme.textTheme.titleMedium),
                          const SizedBox(height: 2),
                          Text(
                            r.isLend && r.startDay.isNotEmpty
                                ? '${formatDayRange(r.startDay, r.endDay)} (${r.days.length} days)'
                                : r.mode.badge,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(children: [RequestStatusChip(status: r.status)]),
              const SizedBox(height: 8),
              Text(_explain(), style: theme.textTheme.bodyMedium),
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 16),
                for (var i = 0; i < actions.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  actions[i],
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.mine});
  final ChatMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final time = message.createdAt == null ? 'Sending…' : DateFormat('d MMM, HH:mm').format(message.createdAt!);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          decoration: BoxDecoration(
            color: mine ? scheme.primary : Colors.white,
            border: mine ? null : Border.all(color: scheme.outlineVariant),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(14),
              topRight: const Radius.circular(14),
              bottomLeft: Radius.circular(mine ? 14 : 4),
              bottomRight: Radius.circular(mine ? 4 : 14),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(message.text,
                    style: theme.textTheme.bodyMedium?.copyWith(color: mine ? scheme.onPrimary : scheme.onSurface)),
              ),
              const SizedBox(height: 2),
              Text(time,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: (mine ? scheme.onPrimary : scheme.onSurfaceVariant).withValues(alpha: 0.8),
                  )),
            ],
          ),
        ),
      ),
    );
  }
}
