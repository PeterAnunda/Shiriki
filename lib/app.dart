import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'data/push_service.dart';
import 'providers.dart';
import 'router.dart';
import 'theme.dart';
import 'widgets/common.dart';

class ShirikiApp extends ConsumerStatefulWidget {
  const ShirikiApp({super.key});

  @override
  ConsumerState<ShirikiApp> createState() => _ShirikiAppState();
}

class _ShirikiAppState extends ConsumerState<ShirikiApp> {
  final _subs = <StreamSubscription<RemoteMessage>>[];
  String? _registeredFor;

  @override
  void initState() {
    super.initState();
    if (!PushService.supported) return;
    // Tapping a notification opens its request
    _subs.add(FirebaseMessaging.onMessageOpenedApp.listen(_open));
    unawaited(FirebaseMessaging.instance.getInitialMessage().then((m) {
      if (m != null) _open(m);
    }));
    // While the app is open, show the notification as a message with a shortcut
    _subs.add(FirebaseMessaging.onMessage.listen((m) {
      final n = m.notification;
      final route = m.data['route'];
      if (n == null) return;
      appMessenger.currentState?.showSnackBar(SnackBar(
        content: Text([n.title, n.body].whereType<String>().join(': ')),
        action: route is String ? SnackBarAction(label: 'Open', onPressed: () => _go(route)) : null,
      ));
    }));
  }

  void _open(RemoteMessage m) {
    final route = m.data['route'];
    if (route is String) _go(route);
  }

  void _go(String route) {
    if (route.startsWith('/requests/')) ref.read(routerProvider).push(route);
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Keep this device's notification token current for whoever is signed in
    ref.listen(myProfileProvider, (_, next) {
      final uid = next.value?.uid;
      if (uid != null && uid != _registeredFor) {
        _registeredFor = uid;
        unawaited(ref.read(pushServiceProvider).refreshIfEnabled(uid).catchError((_) {}));
      }
      if (uid == null) _registeredFor = null;
    });
    return MaterialApp.router(
      title: 'Shiriki',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      scaffoldMessengerKey: appMessenger,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
