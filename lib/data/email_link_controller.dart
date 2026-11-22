import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import 'auth_repository.dart';

class EmailLinkState {
  const EmailLinkState({this.linkAwaitingEmail, this.completing = false, this.error});

  /// A sign-in link opened on a device that doesn't know which email it was sent to.
  final String? linkAwaitingEmail;
  final bool completing;
  final String? error;
}

/// Picks up email sign-in links (from the page URL on the web, or an app link on
/// Android) and finishes signing in.
class EmailLinkController extends Notifier<EmailLinkState> {
  StreamSubscription<Uri>? _sub;

  @override
  EmailLinkState build() {
    ref.onDispose(() => _sub?.cancel());
    return const EmailLinkState();
  }

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  /// Checks the link the app was opened with, then listens for more (Android).
  Future<void> start() async {
    if (kIsWeb) {
      await handle(Uri.base.toString());
      return;
    }
    final links = AppLinks();
    _sub = links.uriLinkStream.listen((uri) => handle(uri.toString()));
    final initial = await links.getInitialLink();
    if (initial != null) await handle(initial.toString());
  }

  Future<void> handle(String link) async {
    // Already signed in, e.g. the web page was refreshed with the old link in the address bar
    if (_repo.currentUser != null || !_repo.isSignInLink(link)) return;
    final email = await _repo.pendingEmail();
    if (email == null) {
      state = EmailLinkState(linkAwaitingEmail: link);
      return;
    }
    await complete(email: email, link: link);
  }

  Future<void> complete({required String email, required String link}) async {
    state = EmailLinkState(linkAwaitingEmail: state.linkAwaitingEmail, completing: true);
    try {
      await _repo.completeSignInLink(email: email, link: link);
      state = const EmailLinkState();
    } catch (e) {
      // Keep the link so the person can correct the email and try again
      state = EmailLinkState(linkAwaitingEmail: link, error: describeAuthError(e));
    }
  }

  void clear() => state = const EmailLinkState();
}

final emailLinkProvider = NotifierProvider<EmailLinkController, EmailLinkState>(EmailLinkController.new);
