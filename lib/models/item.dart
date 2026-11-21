import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/geo.dart';
import 'category.dart';

DateTime? readTime(Object? v) => v is Timestamp ? v.toDate() : null;

class Item {
  const Item({
    required this.id,
    required this.ownerId,
    required this.ownerName,
    required this.title,
    required this.description,
    required this.category,
    required this.mode,
    required this.photoUrls,
    required this.geohash,
    required this.lat,
    required this.lng,
    required this.areaName,
    required this.status,
    this.createdAt,
  });

  final String id;
  final String ownerId;
  final String ownerName;
  final String title;
  final String description;
  final ItemCategory category;
  final ItemMode mode;
  final List<String> photoUrls;
  final String geohash;
  final double lat;
  final double lng;
  final String areaName;
  final ItemStatus status;
  final DateTime? createdAt;

  bool get isAvailable => status == ItemStatus.available;

  double distanceFrom(double fromLat, double fromLng) => Geo.distanceKm(fromLat, fromLng, lat, lng);

  factory Item.fromMap(String id, Map<String, dynamic> m) => Item(
        id: id,
        ownerId: m['ownerId'] as String? ?? '',
        ownerName: m['ownerName'] as String? ?? '',
        title: m['title'] as String? ?? '',
        description: m['description'] as String? ?? '',
        category: ItemCategory.fromName(m['category'] as String?),
        mode: ItemMode.fromName(m['mode'] as String?),
        photoUrls: (m['photoUrls'] as List<dynamic>? ?? const []).whereType<String>().toList(),
        geohash: m['geohash'] as String? ?? '',
        lat: (m['lat'] as num?)?.toDouble() ?? 0,
        lng: (m['lng'] as num?)?.toDouble() ?? 0,
        areaName: m['areaName'] as String? ?? '',
        status: ItemStatus.fromName(m['status'] as String?),
        createdAt: readTime(m['createdAt']),
      );

  /// Fields written to Firestore, without the timestamps (the repository adds those).
  Map<String, Object> toMap() => {
        'ownerId': ownerId,
        'ownerName': ownerName,
        'title': title,
        'description': description,
        'category': category.name,
        'mode': mode.name,
        'photoUrls': photoUrls,
        'geohash': geohash,
        'lat': lat,
        'lng': lng,
        'areaName': areaName,
        'status': status.name,
      };

  Item copyWith({
    String? title,
    String? description,
    ItemCategory? category,
    ItemMode? mode,
    List<String>? photoUrls,
    ItemStatus? status,
  }) =>
      Item(
        id: id,
        ownerId: ownerId,
        ownerName: ownerName,
        title: title ?? this.title,
        description: description ?? this.description,
        category: category ?? this.category,
        mode: mode ?? this.mode,
        photoUrls: photoUrls ?? this.photoUrls,
        geohash: geohash,
        lat: lat,
        lng: lng,
        areaName: areaName,
        status: status ?? this.status,
        createdAt: createdAt,
      );
}

/// An item with its distance from the person browsing.
class NearbyItem {
  const NearbyItem(this.item, this.distanceKm);
  final Item item;
  final double distanceKm;
}
