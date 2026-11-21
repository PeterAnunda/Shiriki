import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../providers.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profile = ref.watch(myProfileProvider).value;
    final phone = ref.watch(authStateProvider).value?.phoneNumber;
    final itemCount = ref.watch(myItemsProvider).value?.length ?? 0;
    if (profile == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final initial = profile.displayName.isEmpty ? '?' : profile.displayName.characters.first.toUpperCase();
    final joined = profile.createdAt == null ? null : DateFormat('MMMM y').format(profile.createdAt!);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: theme.colorScheme.primary,
                    child: Text(initial,
                        style: theme.textTheme.headlineSmall?.copyWith(color: theme.colorScheme.onPrimary)),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(profile.displayName, style: theme.textTheme.titleLarge),
                        Text(profile.areaName, style: theme.textTheme.bodyMedium),
                        if (joined != null)
                          Text('Member since $joined',
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.inventory_2_outlined),
                  title: const Text('Items you\'ve posted'),
                  trailing: Text('$itemCount', style: theme.textTheme.titleMedium),
                  onTap: () => context.go('/mine'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Edit name, area and location'),
                  onTap: () => context.push('/profile/edit'),
                ),
                if (phone != null) ...[
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.phone_outlined),
                    title: const Text('Phone number'),
                    subtitle: Text('$phone (only you can see this)'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: Icon(Icons.logout, color: theme.colorScheme.error),
              title: Text('Sign out', style: TextStyle(color: theme.colorScheme.error)),
              onTap: () => ref.read(authRepositoryProvider).signOut(),
            ),
          ),
        ],
      ),
    );
  }
}
