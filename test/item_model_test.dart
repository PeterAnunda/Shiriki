import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiriki/models/category.dart';
import 'package:shiriki/models/item.dart';

void main() {
  final created = DateTime.utc(2026, 11, 1, 9);
  final map = <String, dynamic>{
    'ownerId': 'u1',
    'ownerName': 'Amina',
    'title': 'Cordless drill',
    'description': 'Two batteries',
    'category': 'tools',
    'mode': 'give',
    'photoUrls': ['https://example.com/a.jpg'],
    'geohash': 'kzf65f',
    'lat': -1.04,
    'lng': 37.08,
    'areaName': 'Thika',
    'status': 'paused',
    'createdAt': Timestamp.fromDate(created),
  };

  test('reads a Firestore document', () {
    final item = Item.fromMap('i1', map);
    expect(item.id, 'i1');
    expect(item.category, ItemCategory.tools);
    expect(item.mode, ItemMode.give);
    expect(item.status, ItemStatus.paused);
    expect(item.isAvailable, isFalse);
    expect(item.photoUrls, hasLength(1));
    expect(item.createdAt?.toUtc(), created);
  });

  test('round-trips through toMap', () {
    final item = Item.fromMap('i1', map);
    final out = item.toMap();
    for (final key in out.keys) {
      expect(out[key], map[key], reason: key);
    }
    expect(out.containsKey('createdAt'), isFalse);
  });

  test('tolerates missing and unknown values', () {
    final item = Item.fromMap('i2', {'category': 'cars', 'mode': null});
    expect(item.category, ItemCategory.other);
    expect(item.mode, ItemMode.lend);
    expect(item.status, ItemStatus.available);
    expect(item.photoUrls, isEmpty);
    expect(item.createdAt, isNull);
  });
}
