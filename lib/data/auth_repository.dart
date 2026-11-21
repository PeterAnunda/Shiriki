import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Phone-number sign-in. Android uses verifyPhoneNumber (with SMS auto-retrieval);
/// the web uses signInWithPhoneNumber, which shows an invisible reCAPTCHA.
class AuthRepository {
  AuthRepository(this._auth);

  final FirebaseAuth _auth;
  ConfirmationResult? _webConfirmation;
  String? _verificationId;
  int? _resendToken;

  Stream<User?> authStateChanges() => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  /// Sends a code to [phoneE164]. [onSignedIn] runs if Android verifies the number
  /// on its own, without the person typing the code.
  Future<void> sendCode(
    String phoneE164, {
    required VoidCallback onCodeSent,
    required void Function(String message) onError,
    VoidCallback? onSignedIn,
  }) async {
    if (kIsWeb) {
      try {
        _webConfirmation = await _auth.signInWithPhoneNumber(phoneE164);
        onCodeSent();
      } on FirebaseAuthException catch (e) {
        onError(describeAuthError(e));
      }
      return;
    }
    await _auth.verifyPhoneNumber(
      phoneNumber: phoneE164,
      forceResendingToken: _resendToken,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (credential) async {
        try {
          await _auth.signInWithCredential(credential);
          onSignedIn?.call();
        } on FirebaseAuthException catch (e) {
          onError(describeAuthError(e));
        }
      },
      verificationFailed: (e) => onError(describeAuthError(e)),
      codeSent: (verificationId, resendToken) {
        _verificationId = verificationId;
        _resendToken = resendToken;
        onCodeSent();
      },
      codeAutoRetrievalTimeout: (verificationId) => _verificationId = verificationId,
    );
  }

  Future<void> confirmCode(String code) async {
    if (kIsWeb) {
      final confirmation = _webConfirmation;
      if (confirmation == null) throw const AuthFlowException('Request a new code first.');
      await confirmation.confirm(code);
      return;
    }
    final id = _verificationId;
    if (id == null) throw const AuthFlowException('Request a new code first.');
    await _auth.signInWithCredential(PhoneAuthProvider.credential(verificationId: id, smsCode: code));
  }

  Future<void> signOut() => _auth.signOut();
}

class AuthFlowException implements Exception {
  const AuthFlowException(this.message);
  final String message;
  @override
  String toString() => message;
}

String describeAuthError(FirebaseAuthException e) {
  switch (e.code) {
    case 'invalid-phone-number':
      return 'That phone number isn\'t valid. Check it and try again.';
    case 'too-many-requests':
    case 'quota-exceeded':
      return 'Too many attempts. Wait a few minutes, then try again.';
    case 'invalid-verification-code':
      return 'That code is wrong. Check the SMS and try again.';
    case 'session-expired':
    case 'code-expired':
      return 'That code has expired. Send a new one.';
    case 'network-request-failed':
      return 'No connection. Check your internet and try again.';
    default:
      return 'Sign-in failed (${e.code}). Try again.';
  }
}
