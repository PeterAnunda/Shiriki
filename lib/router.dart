import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'features/auth/sign_in_screen.dart';
import 'features/browse/browse_screen.dart';
import 'features/home/home_shell.dart';
import 'features/home/splash_screen.dart';
import 'features/items/item_detail_screen.dart';
import 'features/items/item_form_screen.dart';
import 'features/items/my_items_screen.dart';
import 'features/legal/legal_screen.dart';
import 'features/profile/blocked_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/profile/profile_setup_screen.dart';
import 'features/requests/request_form_screen.dart';
import 'features/requests/request_screen.dart';
import 'features/requests/requests_screen.dart';
import 'providers.dart';

/// Tells the router to re-check redirects when sign-in or profile state changes.
class _RouterRefresh extends ChangeNotifier {
  void ping() => notifyListeners();
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh();
  ref.onDispose(refresh.dispose);
  ref.listen(authStateProvider, (_, __) => refresh.ping());
  ref.listen(myProfileProvider, (_, __) => refresh.ping());

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authStateProvider);
      final loc = state.matchedLocation;
      const entry = {'/splash', '/sign-in', '/setup'};

      // Where the person was heading, kept across splash, sign-in and setup
      final from = state.uri.queryParameters['from'] ?? (entry.contains(loc) ? '/' : state.uri.toString());
      String? holdAt(String path) => loc == path ? null : Uri(path: path, queryParameters: {'from': from}).toString();

      // The terms and privacy policy are readable by anyone
      if (loc == '/terms' || loc == '/privacy') return null;

      if (auth.isLoading && !auth.hasValue) return holdAt('/splash');
      if (auth.value == null) return holdAt('/sign-in');

      final profile = ref.read(myProfileProvider);
      if (profile.isLoading && !profile.hasValue) return holdAt('/splash');
      if (profile.value == null) return holdAt('/setup');

      if (!entry.contains(loc)) return null;
      return entry.contains(Uri.parse(from).path) ? '/' : from;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(path: '/sign-in', builder: (_, __) => const SignInScreen()),
      GoRoute(path: '/setup', builder: (_, __) => const ProfileSetupScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => HomeShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/', builder: (_, __) => const BrowseScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/requests', builder: (_, __) => const RequestsScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/mine', builder: (_, __) => const MyItemsScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
          ]),
        ],
      ),
      GoRoute(path: '/items/new', builder: (_, __) => const ItemFormScreen()),
      GoRoute(
        path: '/items/:id',
        builder: (_, state) => ItemDetailScreen(itemId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/items/:id/request',
        builder: (_, state) => RequestFormScreen(itemId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/requests/:id',
        builder: (_, state) => RequestScreen(requestId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/items/:id/edit',
        builder: (_, state) => ItemFormScreen(itemId: state.pathParameters['id']),
      ),
      GoRoute(path: '/terms', builder: (_, __) => const LegalScreen(doc: LegalDoc.terms)),
      GoRoute(path: '/privacy', builder: (_, __) => const LegalScreen(doc: LegalDoc.privacy)),
      GoRoute(path: '/profile/blocked', builder: (_, __) => const BlockedScreen()),
      GoRoute(path: '/profile/edit', builder: (_, __) => const ProfileSetupScreen(editing: true)),
    ],
  );
});
