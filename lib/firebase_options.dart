// Firebase settings for project shiriki-app-c28a7. These values ship inside every
// copy of the app and are not secret; the security rules protect the data.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  DefaultFirebaseOptions._();

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    if (defaultTargetPlatform == TargetPlatform.android) return android;
    throw UnsupportedError('Shiriki runs on Android and the web.');
  }

  /// Used with the local emulators, so nothing touches the real project.
  static FirebaseOptions get emulator => FirebaseOptions(
        apiKey: 'demo-api-key',
        appId: kIsWeb ? '1:000000000000:web:0000000000000000000000' : '1:000000000000:android:0000000000000000000000',
        messagingSenderId: '000000000000',
        projectId: 'demo-shiriki',
        authDomain: 'demo-shiriki.firebaseapp.com',
        storageBucket: 'demo-shiriki.appspot.com',
      );

  static const web = FirebaseOptions(
    apiKey: 'AIzaSyCyt1cq5wyUcRysZxFAEGGZJ-rmq6dyhv0',
    appId: '1:297368053337:web:1dd74d04189ad866da3348',
    messagingSenderId: '297368053337',
    projectId: 'shiriki-app-c28a7',
    authDomain: 'shiriki-app-c28a7.firebaseapp.com',
    storageBucket: 'shiriki-app-c28a7.firebasestorage.app',
    measurementId: 'G-W5S4LFER73',
  );

  // Placeholder until the Android app's App ID and API key are added
  static const android = FirebaseOptions(
    apiKey: 'demo-api-key',
    appId: '1:000000000000:android:0000000000000000000000',
    messagingSenderId: '297368053337',
    projectId: 'shiriki-app-c28a7',
    storageBucket: 'shiriki-app-c28a7.firebasestorage.app',
  );
}
