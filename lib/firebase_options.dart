// Placeholder options for the local emulators (project "demo-shiriki").
// Replace this file by running `flutterfire configure` once the real Firebase project exists.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  DefaultFirebaseOptions._();

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    if (defaultTargetPlatform == TargetPlatform.android) return android;
    throw UnsupportedError('Shiriki runs on Android and the web.');
  }

  static const web = FirebaseOptions(
    apiKey: 'demo-api-key',
    appId: '1:000000000000:web:0000000000000000000000',
    messagingSenderId: '000000000000',
    projectId: 'demo-shiriki',
    authDomain: 'demo-shiriki.firebaseapp.com',
    storageBucket: 'demo-shiriki.appspot.com',
  );

  static const android = FirebaseOptions(
    apiKey: 'demo-api-key',
    appId: '1:000000000000:android:0000000000000000000000',
    messagingSenderId: '000000000000',
    projectId: 'demo-shiriki',
    storageBucket: 'demo-shiriki.appspot.com',
  );
}
