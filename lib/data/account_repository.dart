import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/borrow_request.dart';
import 'request_repository.dart';

class AccountDeletionBlocked implements Exception {
  const AccountDeletionBlocked(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Firebase only deletes accounts that signed in recently.
class RecentSignInRequired implements Exception {
  const RecentSignInRequired();
  @override
  String toString() => 'For your security, sign in again, then delete your account.';
}

/// Deletes an account and everything the app can delete for it.
///
/// Requests and chats stay, because the other person in them still needs their history;
/// they show the name you had, with no way to contact you.
class AccountRepository {
  AccountRepository(this._auth, this._db, this._requests);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final RequestRepository _requests;

  static const recentSignIn = Duration(minutes: 5);

  Future<void> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) return;
    final lastSignIn = user.metadata.lastSignInTime;
    if (lastSignIn == null || DateTime.now().difference(lastSignIn) > recentSignIn) {
      throw const RecentSignInRequired();
    }
    final uid = user.uid;

    // Things lent out must come back first
    final received = await _openRequests('ownerId', uid);
    final sent = await _openRequests('borrowerId', uid);
    if (received.any((r) => r.status == RequestStatus.active)) {
      throw const AccountDeletionBlocked('Someone is borrowing one of your items. Mark it returned first.');
    }
    if (sent.any((r) => r.status == RequestStatus.active)) {
      throw const AccountDeletionBlocked('You\'re borrowing something. Return it and ask the owner to mark it returned.');
    }

    for (final r in received) {
      await _requests.decline(r);
    }
    for (final r in sent) {
      await _requests.cancel(r);
    }

    final items = await _db.collection('items').where('ownerId', isEqualTo: uid).get();
    for (final item in items.docs) {
      final days = await item.reference.collection('days').get();
      await _deleteAll(days.docs.map((d) => d.reference));
      await item.reference.delete();
    }

    final profile = _db.collection('users').doc(uid);
    await _deleteAll((await profile.collection('devices').get()).docs.map((d) => d.reference));
    await _deleteAll((await profile.collection('blocked').get()).docs.map((d) => d.reference));
    await profile.delete();

    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') throw const RecentSignInRequired();
      rethrow;
    }
  }

  Future<List<BorrowRequest>> _openRequests(String field, String uid) async {
    final q = await _db.collection('requests').where(field, isEqualTo: uid).get();
    return q.docs.map((d) => BorrowRequest.fromMap(d.id, d.data())).where((r) => r.status.isOpen).toList();
  }

  Future<void> _deleteAll(Iterable<DocumentReference<Map<String, dynamic>>> refs) async {
    final list = refs.toList();
    // Batches hold up to 500 writes
    for (var i = 0; i < list.length; i += 400) {
      final batch = _db.batch();
      for (final ref in list.skip(i).take(400)) {
        batch.delete(ref);
      }
      await batch.commit();
    }
  }
}
