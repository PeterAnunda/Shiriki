import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config.dart';

/// Events the notification worker understands.
enum NotifyEvent { requested, accepted, declined, cancelled, handedOver, completed, message }

/// Asks the notification worker to tell the other person about something that just happened.
/// Best effort: a failed notification never fails the action itself.
class NotifyClient {
  NotifyClient(this._auth, {http.Client? client}) : _client = client ?? http.Client();

  final FirebaseAuth _auth;
  final http.Client _client;

  void send(String requestId, NotifyEvent event) {
    if (AppConfig.notifyUrl.isEmpty) return;
    unawaited(_send(requestId, event));
  }

  Future<void> _send(String requestId, NotifyEvent event) async {
    try {
      final token = await _auth.currentUser?.getIdToken();
      if (token == null) return;
      await _client.post(
        Uri.parse('${AppConfig.notifyUrl}/notify'),
        headers: {'authorization': 'Bearer $token', 'content-type': 'application/json'},
        body: jsonEncode({'requestId': requestId, 'event': event.name}),
      );
    } catch (_) {
      // Notifications are a nice-to-have; the request itself already succeeded
    }
  }
}

/// Registers this device for push notifications and keeps its token up to date.
class PushService {
  PushService(this._db);

  final FirebaseFirestore _db;
  FirebaseMessaging get _fcm => FirebaseMessaging.instance;
  StreamSubscription<String>? _refresh;

  /// Push is on once the notification worker exists; the web also needs the web push key.
  static bool get supported => AppConfig.notifyUrl.isNotEmpty && (!kIsWeb || AppConfig.webPushKey.isNotEmpty);

  Future<bool> isEnabled() async {
    if (!supported) return false;
    final settings = await _fcm.getNotificationSettings();
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  /// Asks for permission (if needed) and saves this device's token. Returns whether it's on.
  Future<bool> enable(String uid) async {
    if (!supported) return false;
    final settings = await _fcm.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.denied) return false;
    await _save(uid);
    return true;
  }

  /// Re-saves the token without prompting, for people who already said yes.
  Future<void> refreshIfEnabled(String uid) async {
    if (await isEnabled()) await _save(uid);
  }

  Future<void> _save(String uid) async {
    final token = await _fcm.getToken(vapidKey: kIsWeb ? AppConfig.webPushKey : null);
    if (token == null) return;
    await _write(uid, token);
    await _refresh?.cancel();
    _refresh = _fcm.onTokenRefresh.listen((t) => _write(uid, t));
  }

  Future<void> _write(String uid, String token) => _device(uid, token).set({
        'token': token,
        'platform': kIsWeb ? 'web' : 'android',
        'updatedAt': FieldValue.serverTimestamp(),
      });

  DocumentReference<Map<String, dynamic>> _device(String uid, String token) =>
      _db.collection('users').doc(uid).collection('devices').doc(token.replaceAll('/', '_'));

  /// Stops notifications to this device, before signing out.
  Future<void> disable(String uid) async {
    if (!supported) return;
    try {
      await _refresh?.cancel();
      _refresh = null;
      final token = await _fcm.getToken(vapidKey: kIsWeb ? AppConfig.webPushKey : null);
      if (token != null) await _device(uid, token).delete();
      await _fcm.deleteToken();
    } catch (_) {
      // Signing out goes ahead regardless
    }
  }
}
