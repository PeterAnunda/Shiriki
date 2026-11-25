import 'package:cloud_firestore/cloud_firestore.dart';

enum ReportReason {
  unsafe('Unsafe or dangerous'),
  scam('Scam or asking for money'),
  offensive('Rude, abusive or harassing'),
  prohibited('Item not allowed (weapons, drugs, stolen goods)'),
  spam('Spam or fake'),
  other('Something else');

  const ReportReason(this.label);
  final String label;
}

enum ReportTarget { item, user }

/// Reports and block lists.
class SafetyRepository {
  SafetyRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _blocked(String uid) =>
      _db.collection('users').doc(uid).collection('blocked');

  Future<void> report({
    required String reporterId,
    required ReportTarget target,
    required String targetId,
    required ReportReason reason,
    required String details,
  }) =>
      _db.collection('reports').add({
        'reporterId': reporterId,
        'targetType': target.name,
        'targetId': targetId,
        'reason': reason.name,
        'details': details.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });

  Stream<Set<String>> blockedBy(String uid) =>
      _blocked(uid).snapshots().map((q) => q.docs.map((d) => d.id).toSet());

  Future<void> block(String uid, String otherUid) =>
      _blocked(uid).doc(otherUid).set({'createdAt': FieldValue.serverTimestamp()});

  Future<void> unblock(String uid, String otherUid) => _blocked(uid).doc(otherUid).delete();
}
