import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/safety_repository.dart';
import '../providers.dart';
import 'common.dart';

/// The "⋮" menu on items and chats: report the item or the person, and block or unblock them.
class SafetyMenu extends ConsumerWidget {
  const SafetyMenu({super.key, required this.personId, required this.personName, this.itemId});

  final String personId;
  final String personName;

  /// Set when the menu belongs to an item, so the item itself can be reported.
  final String? itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isBlocked = ref.watch(blockedProvider).value?.contains(personId) ?? false;
    return PopupMenuButton<String>(
      tooltip: 'More',
      onSelected: (choice) async {
        switch (choice) {
          case 'report-item':
            await showReportSheet(context, ref, ReportTarget.item, itemId!, 'this item');
          case 'report-person':
            await showReportSheet(context, ref, ReportTarget.user, personId, personName);
          case 'block':
            await confirmBlock(context, ref, personId, personName);
          case 'unblock':
            await unblock(context, ref, personId, personName);
        }
      },
      itemBuilder: (_) => [
        if (itemId != null) const PopupMenuItem(value: 'report-item', child: Text('Report this item')),
        PopupMenuItem(value: 'report-person', child: Text('Report $personName')),
        if (isBlocked)
          PopupMenuItem(value: 'unblock', child: Text('Unblock $personName'))
        else
          PopupMenuItem(value: 'block', child: Text('Block $personName')),
      ],
    );
  }
}

Future<void> showReportSheet(
  BuildContext context,
  WidgetRef ref,
  ReportTarget target,
  String targetId,
  String name,
) async {
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ReportSheet(target: target, targetId: targetId, name: name),
  );
  if (sent == true && context.mounted) {
    showMessage(context, 'Thanks. We\'ll review your report.');
  }
}

Future<void> confirmBlock(BuildContext context, WidgetRef ref, String personId, String name) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Block $name?'),
      content: Text(
        'You won\'t see $name\'s items, and neither of you can send requests or messages to the other. '
        '$name isn\'t told. You can unblock them from your profile.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Go back')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Block')),
      ],
    ),
  );
  if (ok != true) return;
  final uid = ref.read(authStateProvider).value?.uid;
  if (uid == null) return;
  try {
    await ref.read(safetyRepositoryProvider).block(uid, personId);
    if (context.mounted) showMessage(context, '$name is blocked');
  } catch (e) {
    if (context.mounted) showMessage(context, friendlyError(e));
  }
}

Future<void> unblock(BuildContext context, WidgetRef ref, String personId, String name) async {
  final uid = ref.read(authStateProvider).value?.uid;
  if (uid == null) return;
  try {
    await ref.read(safetyRepositoryProvider).unblock(uid, personId);
    if (context.mounted) showMessage(context, '$name is unblocked');
  } catch (e) {
    if (context.mounted) showMessage(context, friendlyError(e));
  }
}

class _ReportSheet extends ConsumerStatefulWidget {
  const _ReportSheet({required this.target, required this.targetId, required this.name});
  final ReportTarget target;
  final String targetId;
  final String name;

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  ReportReason? _reason;
  final _details = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final reason = _reason;
    final uid = ref.read(authStateProvider).value?.uid;
    if (reason == null || uid == null) return;
    setState(() => _sending = true);
    try {
      await ref.read(safetyRepositoryProvider).report(
            reporterId: uid,
            target: widget.target,
            targetId: widget.targetId,
            reason: reason,
            details: _details.text,
          );
      if (mounted) Navigator.pop(context, true);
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
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Report ${widget.name}', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('Reports are private. The person isn\'t told who reported them.', style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            RadioGroup<ReportReason>(
              groupValue: _reason,
              onChanged: (r) => setState(() => _reason = r),
              child: Column(
                children: [
                  for (final r in ReportReason.values)
                    RadioListTile<ReportReason>(value: r, title: Text(r.label), contentPadding: EdgeInsets.zero),
                ],
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _details,
              maxLength: 500,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'What happened? (optional)', alignLabelWithHint: true),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _reason == null || _sending ? null : _send,
              child: Text(_sending ? 'Sending…' : 'Send report'),
            ),
            const SizedBox(height: 8),
            Text(
              'If someone is in danger, call 999 or 112.',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
