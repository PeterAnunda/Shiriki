import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'data/email_link_controller.dart';
import 'firebase_options.dart';

/// Run with `--dart-define=USE_EMULATOR=true` to use the local Firebase emulators.
const useEmulator = bool.fromEnvironment('USE_EMULATOR');
const _emulatorHostOverride = String.fromEnvironment('EMULATOR_HOST');

/// CI screenshots only: `?as=<uid>` in the URL signs in as that demo user on the emulator.
/// Both flags are compile-time constants, so this code is removed from real builds.
const _screenshotMode = bool.fromEnvironment('SCREENSHOT_MODE');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: useEmulator ? DefaultFirebaseOptions.emulator : DefaultFirebaseOptions.currentPlatform,
  );
  if (useEmulator) await _connectEmulators();
  if (useEmulator && _screenshotMode && kIsWeb) await _screenshotSignIn();
  final container = ProviderContainer();
  // Not awaited: the sign-in screen shows progress while a link is being completed
  unawaited(container.read(emailLinkProvider.notifier).start());
  runApp(UncontrolledProviderScope(container: container, child: const ShirikiApp()));
}

Future<void> _connectEmulators() async {
  // The Android emulator reaches the host machine on 10.0.2.2
  final host = _emulatorHostOverride.isNotEmpty
      ? _emulatorHostOverride
      : (!kIsWeb && defaultTargetPlatform == TargetPlatform.android ? '10.0.2.2' : 'localhost');
  await FirebaseAuth.instance.useAuthEmulator(host, 9099);
  FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
}

Future<void> _screenshotSignIn() async {
  final uid = Uri.base.queryParameters['as'];
  if (uid == null) return FirebaseAuth.instance.signOut();
  // The Auth emulator accepts unsigned custom tokens
  String part(Map<String, Object> m) => base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  final token = '${part({'alg': 'none', 'typ': 'JWT'})}.${part({
        'iss': 'firebase-auth-emulator@example.com',
        'sub': 'firebase-auth-emulator@example.com',
        'aud': 'https://identitytoolkit.googleapis.com/google.identity.identitytoolkit.v1.IdentityToolkit',
        'iat': now,
        'exp': now + 3600,
        'uid': uid,
      })}.';
  await FirebaseAuth.instance.signInWithCustomToken(token);
}
