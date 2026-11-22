import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/category.dart';
import '../../providers.dart';
import '../../widgets/common.dart';

class MyItemsScreen extends ConsumerWidget {
  const MyItemsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final items = ref.watch(myItemsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('My items')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/items/new'),
        icon: const Icon(Icons.add),
        label: const Text('Post an item'),
      ),
      body: items.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(message: friendlyError(e), onRetry: () => ref.invalidate(myItemsProvider)),
        data: (list) {
          if (list.isEmpty) {
            return const EmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'You haven\'t posted anything yet',
              message: 'Got a ladder, a tent or a stack of books you rarely use? Share it with your neighbours.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final item = list[i];
              return Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.all(8),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 56,
                      height: 56,
                      child: ItemPhoto(
                        url: item.photoUrls.isEmpty ? null : item.photoUrls.first,
                        category: item.category,
                        iconSize: 24,
                        width: 160,
                      ),
                    ),
                  ),
                  title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text('${item.mode.badge}, ${item.status.label.toLowerCase()}'),
                  trailing: item.status == ItemStatus.available
                      ? null
                      : Icon(Icons.visibility_off_outlined, color: theme.colorScheme.onSurfaceVariant),
                  onTap: () => context.push('/items/${item.id}'),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
