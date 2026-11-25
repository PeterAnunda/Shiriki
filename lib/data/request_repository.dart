import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/booking.dart';
import '../models/borrow_request.dart';
import '../models/category.dart';
import '../models/item.dart';
import '../models/profile.dart';
import 'push_service.dart';

class BookingClashException implements Exception {
  const BookingClashException();
  @override
  String toString() => 'Some of those days were booked by someone else in the meantime. '
      'Ask the borrower to pick other dates.';
}

class RequestRepository {
  RequestRepository(this._db, [this._notify]);

  final FirebaseFirestore _db;
  final NotifyClient? _notify;

  CollectionReference<Map<String, dynamic>> get _requests => _db.collection('requests');
  CollectionReference<Map<String, dynamic>> _days(String itemId) =>
      _db.collection('items').doc(itemId).collection('days');

  List<BorrowRequest> _list(QuerySnapshot<Map<String, dynamic>> q) =>
      q.docs.map((d) => BorrowRequest.fromMap(d.id, d.data())).toList();

  Stream<List<BorrowRequest>> received(String uid) => _requests
      .where('ownerId', isEqualTo: uid)
      .orderBy('updatedAt', descending: true)
      .limit(100)
      .snapshots()
      .map(_list);

  Stream<List<BorrowRequest>> sent(String uid) => _requests
      .where('borrowerId', isEqualTo: uid)
      .orderBy('updatedAt', descending: true)
      .limit(100)
      .snapshots()
      .map(_list);

  Stream<BorrowRequest?> watch(String id) => _requests.doc(id).snapshots().map((s) {
        final data = s.data();
        return data == null ? null : BorrowRequest.fromMap(s.id, data);
      });

  /// This person's open request for an item, if they already asked.
  Stream<BorrowRequest?> openRequest({required String itemId, required String borrowerId}) => _requests
      .where('borrowerId', isEqualTo: borrowerId)
      .where('itemId', isEqualTo: itemId)
      .snapshots()
      .map((q) {
        for (final r in _list(q)) {
          if (r.status.isOpen) return r;
        }
        return null;
      });

  /// Booked days for an item from today on, as merged ranges.
  Stream<List<DayRange>> bookedRanges(String itemId) {
    final today = dayKey(DateTime.now());
    return _days(itemId)
        .where(FieldPath.documentId, isGreaterThanOrEqualTo: today)
        .snapshots()
        .map((q) => mergeDays(q.docs.map((d) => d.id)));
  }

  Future<String> create({
    required Item item,
    required Profile borrower,
    String? startDay,
    String? endDay,
    required String message,
  }) async {
    final ref = _requests.doc();
    await ref.set({
      'itemId': item.id,
      'ownerId': item.ownerId,
      'ownerName': item.ownerName,
      'borrowerId': borrower.uid,
      'borrowerName': borrower.displayName,
      'itemTitle': item.title,
      'itemCategory': item.category.name,
      'itemPhoto': item.photoUrls.isEmpty ? '' : item.photoUrls.first,
      'mode': item.mode.name,
      'startDay': item.mode == ItemMode.lend ? startDay : '',
      'endDay': item.mode == ItemMode.lend ? endDay : '',
      'message': message.trim(),
      'status': RequestStatus.pending.name,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    _notify?.send(ref.id, NotifyEvent.requested);
    return ref.id;
  }

  /// Accepts a request. For lending, every day is claimed in the same batch; the
  /// database refuses a day that's already taken, so overlapping bookings fail as a whole.
  Future<void> accept(BorrowRequest r) async {
    final batch = _db.batch();
    if (r.isLend) {
      final days = r.days;
      final taken = await _days(r.itemId)
          .where(FieldPath.documentId, whereIn: days.length <= 30 ? days : days.sublist(0, 30))
          .get();
      if (taken.docs.isNotEmpty) throw const BookingClashException();
      for (final d in days) {
        batch.set(_days(r.itemId).doc(d), {'requestId': r.id});
      }
    }
    batch.update(_requests.doc(r.id), _status(RequestStatus.accepted));
    try {
      await batch.commit();
    } on FirebaseException catch (e) {
      // A day taken between the check and the write shows up as a refused write
      if (r.isLend && e.code == 'permission-denied') throw const BookingClashException();
      rethrow;
    }
    _notify?.send(r.id, NotifyEvent.accepted);
  }

  Future<void> decline(BorrowRequest r) async {
    await _closeWith(r, RequestStatus.declined);
    _notify?.send(r.id, NotifyEvent.declined);
  }

  Future<void> cancel(BorrowRequest r) async {
    await _closeWith(r, RequestStatus.cancelled);
    _notify?.send(r.id, NotifyEvent.cancelled);
  }

  Future<void> markHandedOver(BorrowRequest r) async {
    await _requests.doc(r.id).update(_status(RequestStatus.active));
    _notify?.send(r.id, NotifyEvent.handedOver);
  }

  /// Returned (lending) or collected (giving). A given-away item is also marked as given.
  Future<void> complete(BorrowRequest r) async {
    final batch = _db.batch();
    if (r.isLend) {
      // Free any days left if it came back early
      final today = dayKey(DateTime.now());
      for (final d in r.days.where((d) => d.compareTo(today) >= 0)) {
        batch.delete(_days(r.itemId).doc(d));
      }
    } else {
      batch.update(_db.collection('items').doc(r.itemId), {
        'status': ItemStatus.given.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    batch.update(_requests.doc(r.id), _status(RequestStatus.completed));
    await batch.commit();
    _notify?.send(r.id, NotifyEvent.completed);
  }

  Future<void> _closeWith(BorrowRequest r, RequestStatus status) async {
    final batch = _db.batch();
    if (r.isLend && r.status == RequestStatus.accepted) {
      for (final d in r.days) {
        batch.delete(_days(r.itemId).doc(d));
      }
    }
    batch.update(_requests.doc(r.id), _status(status));
    await batch.commit();
  }

  Map<String, Object> _status(RequestStatus s) => {'status': s.name, 'updatedAt': FieldValue.serverTimestamp()};

  // Chat

  Stream<List<ChatMessage>> messages(String requestId) => _requests
      .doc(requestId)
      .collection('messages')
      .orderBy('createdAt')
      .limitToLast(200)
      .snapshots()
      .map((q) => q.docs.map((d) => ChatMessage.fromMap(d.id, d.data())).toList());

  Future<void> send({required String requestId, required String senderId, required String text}) async {
    final batch = _db.batch();
    batch.set(_requests.doc(requestId).collection('messages').doc(), {
      'senderId': senderId,
      'text': text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(_requests.doc(requestId), {
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastMessageBy': senderId,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    _notify?.send(requestId, NotifyEvent.message);
  }

  Future<void> markSeen(BorrowRequest r, String uid) => _requests
      .doc(r.id)
      .update({r.isOwner(uid) ? 'ownerSeenAt' : 'borrowerSeenAt': FieldValue.serverTimestamp()});
}
