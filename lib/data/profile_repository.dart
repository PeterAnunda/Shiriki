import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/geo.dart';
import '../models/profile.dart';

class ProfileRepository {
  ProfileRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String uid) => _db.collection('users').doc(uid);

  Stream<Profile?> watch(String uid) => _doc(uid).snapshots().map((snap) {
        final data = snap.data();
        return data == null ? null : Profile.fromMap(snap.id, data);
      });

  Future<void> save({
    required String uid,
    required String displayName,
    required String areaName,
    required ApproxLocation location,
    required bool isNew,
  }) {
    final fields = <String, Object>{
      'displayName': displayName.trim(),
      'areaName': areaName.trim(),
      'geohash': location.geohash,
      'lat': location.lat,
      'lng': location.lng,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (isNew) {
      return _doc(uid).set({...fields, 'createdAt': FieldValue.serverTimestamp()});
    }
    return _doc(uid).update(fields);
  }
}
