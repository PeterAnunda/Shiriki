import 'package:material_ui/material_ui.dart';

import '../data/photo_uploader.dart';
import '../models/category.dart';
import '../theme.dart';

/// A photo from a URL, or the category icon when there's no photo or it fails to load.
class ItemPhoto extends StatelessWidget {
  const ItemPhoto({super.key, required this.url, required this.category, this.iconSize = 40, this.width = 600});

  final String? url;
  final ItemCategory category;
  final double iconSize;

  /// Pixel width requested from the image service, so phones don't download full-size photos.
  final int width;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(
      color: scheme.primaryContainer.withValues(alpha: 0.5),
      child: Center(child: Icon(category.icon, size: iconSize, color: scheme.primary)),
    );
    final u = url;
    if (u == null) return placeholder;
    return Image.network(
      photoAtWidth(u, width),
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => placeholder,
      loadingBuilder: (context, child, progress) => progress == null ? child : placeholder,
    );
  }
}

class ModeBadge extends StatelessWidget {
  const ModeBadge({super.key, required this.mode});
  final ItemMode mode;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final give = mode == ItemMode.give;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: give ? AppColors.marigold : scheme.primaryContainer,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(
          mode.badge,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: give ? AppColors.marigoldInk : scheme.onPrimaryContainer,
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: theme.colorScheme.primary.withValues(alpha: 0.7)),
            const SizedBox(height: 16),
            Text(title, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => EmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'Couldn\'t load this',
        message: message,
        action: onRetry == null ? null : OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
      );
}

/// Lets code outside a screen (like incoming notifications) show a message.
final appMessenger = GlobalKey<ScaffoldMessengerState>();

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// A short, readable message for errors shown to people.
String friendlyError(Object error) {
  if (error is PhotoUploadException) return error.message;
  final text = error.toString();
  if (text.contains('permission-denied')) return 'You don\'t have permission to do that.';
  if (text.contains('unavailable') || text.contains('network')) {
    return 'No connection. Check your internet and try again.';
  }
  return 'Something went wrong. Try again.';
}
