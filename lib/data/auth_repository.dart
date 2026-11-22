import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';

/// Passwordless email-link sign-in and Google sign-in.
class AuthRepository {
  AuthRepository(this._auth);

  final FirebaseAuth _auth;
  static const _pendingEmailKey = 'pendingSignInEmail';
  bool _googleReady = false;

  Stream<User?> authStateChanges() => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  /// Google sign-in works on the web out of the box; Android needs the web client ID.
  static bool get googleAvailable => kIsWeb || AppConfig.googleWebClientId.isNotEmpty;

  // Email link

  ActionCodeSettings _linkSettings() => ActionCodeSettings(
        // The web app opens the link itself; Android opens it through the app's link domain
        url: kIsWeb ? '${Uri.base.origin}/' : 'https://${AppConfig.authLinkDomain}/',
        handleCodeInApp: true,
        androidPackageName: AppConfig.androidPackage,
        androidInstallApp: true,
        androidMinimumVersion: '23',
        linkDomain: kIsWeb ? null : AppConfig.authLinkDomain,
      );

  Future<void> sendSignInLink(String email) async {
    await _auth.sendSignInLinkToEmail(email: email, actionCodeSettings: _linkSettings());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pendingEmailKey, email);
  }

  bool isSignInLink(String link) => _auth.isSignInWithEmailLink(link);

  /// The email a link was sent to from this device, if any.
  Future<String?> pendingEmail() async => (await SharedPreferences.getInstance()).getString(_pendingEmailKey);

  Future<void> completeSignInLink({required String email, required String link}) async {
    await _auth.signInWithEmailLink(email: email, emailLink: link);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pendingEmailKey);
  }

  // Google

  Future<void> signInWithGoogle() async {
    if (kIsWeb) {
      await _auth.signInWithPopup(GoogleAuthProvider());
      return;
    }
    final google = GoogleSignIn.instance;
    if (!_googleReady) {
      await google.initialize(serverClientId: AppConfig.googleWebClientId);
      _googleReady = true;
    }
    final account = await google.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) throw const AuthFlowException('Google didn\'t return an ID token. Try again.');
    await _auth.signInWithCredential(GoogleAuthProvider.credential(idToken: idToken));
  }

  Future<void> signOut() async {
    if (!kIsWeb && _googleReady) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {
        // Firebase sign-out below is what matters
      }
    }
    await _auth.signOut();
  }
}

class AuthFlowException implements Exception {
  const AuthFlowException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// A short message for people, from any sign-in error.
String describeAuthError(Object error) {
  if (error is AuthFlowException) return error.message;
  if (error is GoogleSignInException) {
    return error.code == GoogleSignInExceptionCode.canceled
        ? 'Google sign-in was cancelled.'
        : 'Google sign-in didn\'t work. Try again, or use your email.';
  }
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'invalid-email':
        return 'That email address isn\'t valid.';
      case 'invalid-action-code':
      case 'expired-action-code':
        return 'That sign-in link has expired or was already used. Send a new one.';
      case 'too-many-requests':
      case 'quota-exceeded':
        return 'Too many attempts. Wait a few minutes, then try again.';
      case 'popup-closed-by-user':
      case 'cancelled-popup-request':
        return 'The Google window was closed before signing in.';
      case 'popup-blocked':
        return 'Your browser blocked the Google window. Allow pop-ups for this site and try again.';
      case 'user-disabled':
        return 'This account has been suspended.';
      case 'network-request-failed':
        return 'No connection. Check your internet and try again.';
      default:
        return 'Sign-in failed (${error.code}). Try again.';
    }
  }
  return 'Sign-in failed. Try again.';
}
