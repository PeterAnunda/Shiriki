import 'item.dart';

class Profile {
  const Profile({
    required this.uid,
    required this.displayName,
    required this.areaName,
    required this.geohash,
    required this.lat,
    required this.lng,
    this.createdAt,
  });

  final String uid;
  final String displayName;
  final String areaName;
  final String geohash;
  final double lat;
  final double lng;
  final DateTime? createdAt;

  factory Profile.fromMap(String uid, Map<String, dynamic> m) => Profile(
        uid: uid,
        displayName: m['displayName'] as String? ?? '',
        areaName: m['areaName'] as String? ?? '',
        geohash: m['geohash'] as String? ?? '',
        lat: (m['lat'] as num?)?.toDouble() ?? 0,
        lng: (m['lng'] as num?)?.toDouble() ?? 0,
        createdAt: readTime(m['createdAt']),
      );
}
