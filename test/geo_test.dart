import 'package:flutter_test/flutter_test.dart';
import 'package:shiriki/core/geo.dart';

void main() {
  group('encode', () {
    test('matches published reference values', () {
      expect(Geo.encode(57.64911, 10.40744, 11), 'u4pruydqqvj');
      expect(Geo.encode(42.6, -5.6, 5), 'ezs42');
    });

    test('encodes Kenyan towns', () {
      expect(Geo.encode(-1.0388, 37.0834, 6), 'kzf65f'); // Thika
      expect(Geo.encode(-1.2864, 36.8172, 6), 'kzf0tv'); // Nairobi CBD
    });
  });

  group('decode', () {
    test('the cell contains the encoded point', () {
      final box = Geo.decode(Geo.encode(-1.0388, 37.0834, 7));
      expect(-1.0388, inInclusiveRange(box.latMin, box.latMax));
      expect(37.0834, inInclusiveRange(box.lngMin, box.lngMax));
    });

    test('rejects invalid characters', () {
      expect(() => Geo.decode('kzfa'), throwsFormatException);
    });
  });

  group('cellAndNeighbours', () {
    test('returns the cell and its eight neighbours', () {
      final cells = Geo.cellAndNeighbours('kzf65f');
      expect(cells, hasLength(9));
      expect(cells, contains('kzf65f'));
      expect(cells.every((c) => c.length == 6), isTrue);
    });

    test('neighbours are adjacent to the centre cell', () {
      final centre = Geo.decode('kzf65f');
      final h = centre.latMax - centre.latMin;
      final w = centre.lngMax - centre.lngMin;
      for (final c in Geo.cellAndNeighbours('kzf65f')) {
        final b = Geo.decode(c);
        expect((b.centerLat - centre.centerLat).abs(), lessThan(h * 1.01));
        expect((b.centerLng - centre.centerLng).abs(), lessThan(w * 1.01));
      }
    });

    test('wraps across the date line', () {
      final cells = Geo.cellAndNeighbours(Geo.encode(0.1, 179.99, 5));
      expect(cells, hasLength(9));
      expect(cells.any((c) => Geo.decode(c).centerLng < 0), isTrue);
    });
  });

  group('precisionForRadius', () {
    test('cells cover the radius', () {
      for (final r in [0.5, 2.0, 5.0, 10.0, 25.0]) {
        final p = Geo.precisionForRadius(r, -1.0);
        final (h, w) = Geo.cellSizeKm(p, -1.0);
        expect(h, greaterThanOrEqualTo(r));
        expect(w, greaterThanOrEqualTo(r));
      }
    });

    test('smaller radius means finer cells', () {
      expect(Geo.precisionForRadius(2, -1), greaterThan(Geo.precisionForRadius(25, -1)));
    });
  });

  test('distanceKm matches a reference value', () {
    // Nairobi CBD to Thika
    expect(Geo.distanceKm(-1.2864, 36.8172, -1.0388, 37.0834), closeTo(40.42, 0.01));
    expect(Geo.distanceKm(-1, 37, -1, 37), 0);
  });

  test('approximate stores only the 6-character cell centre', () {
    final a = Geo.approximate(-1.03881, 37.08342);
    expect(a.geohash, 'kzf65f');
    final box = Geo.decode(a.geohash);
    expect(a.lat, box.centerLat);
    expect(a.lng, box.centerLng);
  });

  test('formatDistance', () {
    expect(formatDistance(0.3), 'Under 1 km');
    expect(formatDistance(1.2), '1 km');
    expect(formatDistance(1.3), '1.5 km');
    expect(formatDistance(4.8), '5 km');
    expect(formatDistance(12.4), '12 km');
  });
}
