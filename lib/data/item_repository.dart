import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/geo.dart';
import '../models/category.dart';
import '../models/item.dart';
import '../models/profile.dart';
import 'photo_uploader.dart';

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

/// Shown on the post button while saving: "Uploading photo 1 of 2…", then "Saving…".
typedef ProgressCallback = void Function(String step);

class SaveTimeoutException implements Exception {
  const SaveTimeoutException();
  @override
  String toString() => 'Your connection is slow, so this is still saving. It will appear once it reaches Shiriki.';
}

class ItemRepository {
  ItemRepository(this._db, this._photos);

  final FirebaseFirestore _db;
  final PhotoUploader _photos;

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
    ProgressCallback? onProgress,
  }) async {
    final ref = _items.doc();
    final urls = await _upload(photos, onProgress);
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
    onProgress?.call('Saving…');
    await _withTimeout(ref.set({
      ...item.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }));
    return ref.id;
  }

  /// Saves edits. [keptUrls] are the existing photos still wanted; [newPhotos] are added after them.
  Future<void> update({
    required Item item,
    required ItemDraft draft,
    required List<String> keptUrls,
    required List<PickedPhoto> newPhotos,
    ProgressCallback? onProgress,
  }) async {
    final added = await _upload(newPhotos, onProgress);
    final updated = item.copyWith(
      title: draft.title.trim(),
      description: draft.description.trim(),
      category: draft.category,
      mode: draft.mode,
      photoUrls: [...keptUrls, ...added],
    );
    onProgress?.call('Saving…');
    await _withTimeout(_items.doc(item.id).update({...updated.toMap(), 'updatedAt': FieldValue.serverTimestamp()}));
  }

  Future<void> setStatus(Item item, ItemStatus status) => _items
      .doc(item.id)
      .update({'status': status.name, 'updatedAt': FieldValue.serverTimestamp()});

  // Photos stay on Cloudinary: deleting them needs a signed request, which the app can't make
  Future<void> delete(Item item) => _items.doc(item.id).delete();

  Future<List<String>> _upload(List<PickedPhoto> photos, ProgressCallback? onProgress) async {
    final urls = <String>[];
    for (var i = 0; i < photos.length; i++) {
      onProgress?.call(photos.length == 1 ? 'Uploading photo…' : 'Uploading photo ${i + 1} of ${photos.length}…');
      urls.add(await _photos.upload(photos[i]));
    }
    return urls;
  }

  /// Firestore keeps a write and sends it when the connection allows, so a slow write isn't lost;
  /// after a while, stop waiting and tell the person instead of spinning forever.
  Future<void> _withTimeout(Future<void> write) => write.timeout(
        const Duration(seconds: 30),
        onTimeout: () => throw const SaveTimeoutException(),
      );
}
