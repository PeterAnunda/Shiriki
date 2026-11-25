import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../data/account_repository.dart';
import '../../providers.dart';
import '../../widgets/common.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profile = ref.watch(myProfileProvider).value;
    final email = ref.watch(authStateProvider).value?.email;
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
                if (email != null) ...[
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.email_outlined),
                    title: const Text('Email'),
                    subtitle: Text('$email (only you can see this)'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.block),
                  title: const Text('Blocked people'),
                  onTap: () => context.push('/profile/blocked'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('Terms of use'),
                  onTap: () => context.push('/terms'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Privacy policy'),
                  onTap: () => context.push('/privacy'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: const Text('Sign out'),
                  onTap: () async {
                    await ref.read(pushServiceProvider).disable(profile.uid);
                    await ref.read(authRepositoryProvider).signOut();
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.delete_forever_outlined, color: theme.colorScheme.error),
                  title: Text('Delete account', style: TextStyle(color: theme.colorScheme.error)),
                  onTap: () => _deleteAccount(context, ref),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete your account?'),
        content: const Text(
          'This deletes your profile and all your items, declines requests waiting on you and cancels '
          'your open requests. Your past chats stay visible to the other person, under your name.\n\n'
          'This can\'t be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep my account')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    showMessage(context, 'Deleting your account…');
    try {
      await ref.read(accountRepositoryProvider).deleteAccount();
      // Signed out: the router returns to the sign-in screen
    } on RecentSignInRequired catch (e) {
      if (!context.mounted) return;
      showMessage(context, e.toString());
      await ref.read(authRepositoryProvider).signOut();
    } on AccountDeletionBlocked catch (e) {
      if (context.mounted) showMessage(context, e.message);
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyError(e));
    }
  }
}
