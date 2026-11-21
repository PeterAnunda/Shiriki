import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../core/geo.dart';
import '../models/category.dart';
import '../models/item.dart';
import '../models/profile.dart';

/// A photo picked on the device and not uploaded yet.
class PickedPhoto {
  const PickedPhoto(this.bytes, this.contentType);
  final Uint8List bytes;
  final String contentType;
}

class ItemDraft {
  const ItemDraft({
    required this.title,
    required this.description,
    required this.category,
    required this.mode,
  });
  final String title;
  final String description;
  final ItemCategory category;
  final ItemMode mode;
}

class ItemRepository {
  ItemRepository(this._db, this._storage);

  final FirebaseFirestore _db;
  final FirebaseStorage _storage;

  CollectionReference<Map<String, dynamic>> get _items => _db.collection('items');

  Stream<Item?> watch(String id) => _items.doc(id).snapshots().map((snap) {
        final data = snap.data();
        return data == null ? null : Item.fromMap(snap.id, data);
      });

  Stream<List<Item>> watchOwnedBy(String uid) => _items
      .where('ownerId', isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((q) => q.docs.map((d) => Item.fromMap(d.id, d.data())).toList());

  /// Available items within [radiusKm] of a point, closest first.
  ///
  /// Picks a geohash precision whose cells are at least the radius in size, then
  /// queries the cell around the point and its eight neighbours as prefix ranges.
  /// Results are merged, filtered by true distance and sorted.
  Future<List<NearbyItem>> nearby({
    required double lat,
    required double lng,
    required double radiusKm,
    String? excludeOwnerId,
    int perCellLimit = 60,
  }) async {
    final precision = Geo.precisionForRadius(radiusKm, lat);
    final center = Geo.encode(lat, lng, precision);
    final snapshots = await Future.wait(Geo.cellAndNeighbours(center).map((cell) => _items
        .where('status', isEqualTo: ItemStatus.available.name)
        .orderBy('geohash')
        .startAt([cell])
        .endAt(['$cell'])
        .limit(perCellLimit)
        .get()));

    final seen = <String>{};
    final results = <NearbyItem>[];
    for (final snap in snapshots) {
      for (final doc in snap.docs) {
        if (!seen.add(doc.id)) continue;
        final item = Item.fromMap(doc.id, doc.data());
        if (item.ownerId == excludeOwnerId) continue;
        final d = item.distanceFrom(lat, lng);
        if (d <= radiusKm) results.add(NearbyItem(item, d));
      }
    }
    results.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return results;
  }

  Future<String> create({
    required Profile owner,
    required ItemDraft draft,
    required List<PickedPhoto> photos,
  }) async {
    final ref = _items.doc();
    final urls = await _upload(owner.uid, ref.id, photos);
    final item = Item(
      id: ref.id,
      ownerId: owner.uid,
      ownerName: owner.displayName,
      title: draft.title.trim(),
      description: draft.description.trim(),
      category: draft.category,
      mode: draft.mode,
      photoUrls: urls,
      geohash: owner.geohash,
      lat: owner.lat,
      lng: owner.lng,
      areaName: owner.areaName,
      status: ItemStatus.available,
    );
    try {
      await ref.set({
        ...item.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      await _deleteUrls(urls);
      rethrow;
    }
    return ref.id;
  }

  /// Saves edits. [keptUrls] are the existing photos still wanted; [newPhotos] are added after them.
  Future<void> update({
    required Item item,
    required ItemDraft draft,
    required List<String> keptUrls,
    required List<PickedPhoto> newPhotos,
  }) async {
    final added = await _upload(item.ownerId, item.id, newPhotos);
    final updated = item.copyWith(
      title: draft.title.trim(),
      description: draft.description.trim(),
      category: draft.category,
      mode: draft.mode,
      photoUrls: [...keptUrls, ...added],
    );
    try {
      await _items.doc(item.id).update({...updated.toMap(), 'updatedAt': FieldValue.serverTimestamp()});
    } catch (_) {
      await _deleteUrls(added);
      rethrow;
    }
    await _deleteUrls(item.photoUrls.where((u) => !keptUrls.contains(u)));
  }

  Future<void> setStatus(Item item, ItemStatus status) => _items
      .doc(item.id)
      .update({'status': status.name, 'updatedAt': FieldValue.serverTimestamp()});

  Future<void> delete(Item item) async {
    await _items.doc(item.id).delete();
    await _deleteUrls(item.photoUrls);
  }

  Future<List<String>> _upload(String uid, String itemId, List<PickedPhoto> photos) async {
    final urls = <String>[];
    final stamp = DateTime.now().microsecondsSinceEpoch;
    try {
      for (var i = 0; i < photos.length; i++) {
        final p = photos[i];
        final ext = p.contentType.endsWith('png') ? 'png' : (p.contentType.endsWith('webp') ? 'webp' : 'jpg');
        final ref = _storage.ref('items/$uid/$itemId/${stamp}_$i.$ext');
        await ref.putData(p.bytes, SettableMetadata(contentType: p.contentType));
        urls.add(await ref.getDownloadURL());
      }
    } catch (_) {
      await _deleteUrls(urls);
      rethrow;
    }
    return urls;
  }

  // Best effort: a photo that fails to delete is not worth failing the user's action over
  Future<void> _deleteUrls(Iterable<String> urls) async {
    for (final url in urls) {
      try {
        await _storage.refFromURL(url).delete();
      } catch (_) {
        // Leave it; storage clean-up can run later
      }
    }
  }
}
