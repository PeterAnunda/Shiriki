import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/profile.dart';
import '../../providers.dart';
import '../../widgets/common.dart';
import '../../widgets/safety_menu.dart';

final _profileByIdProvider = FutureProvider.family<Profile?, String>((ref, uid) async {
  final snap = await FirebaseFirestore.instance.collection('users').doc(uid).get();
  final data = snap.data();
  return data == null ? null : Profile.fromMap(snap.id, data);
});

class BlockedScreen extends ConsumerWidget {
  const BlockedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocked = ref.watch(blockedProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Blocked people')),
      body: blocked.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(message: friendlyError(e)),
        data: (ids) {
          if (ids.isEmpty) {
            return const EmptyState(
              icon: Icons.block,
              title: 'You haven\'t blocked anyone',
              message: 'Block someone from the ⋮ menu on their item or in a chat.',
            );
          }
          final list = ids.toList()..sort();
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final profile = ref.watch(_profileByIdProvider(list[i])).value;
              final name = profile?.displayName ?? 'Former member';
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.block),
                  title: Text(name),
                  subtitle: profile == null ? null : Text(profile.areaName),
                  trailing: TextButton(
                    onPressed: () => unblock(context, ref, list[i], name),
                    child: const Text('Unblock'),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
