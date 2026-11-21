import 'dart:math' as math;

/// Geohash encoding and the helpers Shiriki uses to find items near a point.
///
/// A geohash splits the world into a grid and names each cell with a short
/// string. Cells that share a prefix are close together, so "items near me"
/// becomes a handful of range queries on one indexed field.
class Geo {
  Geo._();

  static const _base32 = '0123456789bcdefghjkmnpqrstuvwxyz';
  static const earthRadiusKm = 6371.0;

  /// Precision used for every stored location: a cell of roughly 1.2 km by 0.6 km,
  /// so nobody's exact home is ever saved.
  static const storedPrecision = 6;

  static String encode(double lat, double lng, [int precision = 9]) {
    var latMin = -90.0, latMax = 90.0;
    var lngMin = -180.0, lngMax = 180.0;
    final out = StringBuffer();
    var bit = 0, ch = 0;
    var evenBit = true;
    while (out.length < precision) {
      if (evenBit) {
        final mid = (lngMin + lngMax) / 2;
        if (lng >= mid) {
          ch = (ch << 1) | 1;
          lngMin = mid;
        } else {
          ch = ch << 1;
          lngMax = mid;
        }
      } else {
        final mid = (latMin + latMax) / 2;
        if (lat >= mid) {
          ch = (ch << 1) | 1;
          latMin = mid;
        } else {
          ch = ch << 1;
          latMax = mid;
        }
      }
      evenBit = !evenBit;
      if (++bit == 5) {
        out.write(_base32[ch]);
        bit = 0;
        ch = 0;
      }
    }
    return out.toString();
  }

  /// The bounding box of a geohash cell.
  static GeoBox decode(String hash) {
    var latMin = -90.0, latMax = 90.0;
    var lngMin = -180.0, lngMax = 180.0;
    var evenBit = true;
    for (final c in hash.toLowerCase().split('')) {
      final idx = _base32.indexOf(c);
      if (idx < 0) throw FormatException('Invalid geohash character', hash);
      for (var n = 4; n >= 0; n--) {
        final bitN = (idx >> n) & 1;
        if (evenBit) {
          final mid = (lngMin + lngMax) / 2;
          if (bitN == 1) {
            lngMin = mid;
          } else {
            lngMax = mid;
          }
        } else {
          final mid = (latMin + latMax) / 2;
          if (bitN == 1) {
            latMin = mid;
          } else {
            latMax = mid;
          }
        }
        evenBit = !evenBit;
      }
    }
    return GeoBox(latMin, latMax, lngMin, lngMax);
  }

  /// The cell itself plus its eight neighbours, wrapping around the date line.
  static List<String> cellAndNeighbours(String hash) {
    final box = decode(hash);
    final h = box.latMax - box.latMin;
    final w = box.lngMax - box.lngMin;
    final lat = box.centerLat, lng = box.centerLng;
    final cells = <String>{};
    for (final dy in [-1, 0, 1]) {
      final nLat = lat + dy * h;
      if (nLat > 90 || nLat < -90) continue;
      for (final dx in [-1, 0, 1]) {
        cells.add(encode(nLat, _wrapLng(lng + dx * w), hash.length));
      }
    }
    return cells.toList();
  }

  /// The longest precision whose cells are at least [radiusKm] tall and wide,
  /// so the cell around a point and its neighbours cover the whole radius.
  static int precisionForRadius(double radiusKm, double atLat) {
    for (var p = 9; p >= 1; p--) {
      final (hKm, wKm) = cellSizeKm(p, atLat);
      if (hKm >= radiusKm && wKm >= radiusKm) return p;
    }
    return 1;
  }

  static (double, double) cellSizeKm(int precision, double atLat) {
    final bits = precision * 5;
    final lngBits = (bits / 2).ceil();
    final latBits = bits ~/ 2;
    final hDeg = 180 / math.pow(2, latBits);
    final wDeg = 360 / math.pow(2, lngBits);
    const kmPerDeg = math.pi * earthRadiusKm / 180;
    return (hDeg * kmPerDeg, wDeg * kmPerDeg * math.cos(atLat * math.pi / 180));
  }

  /// Great-circle distance in kilometres.
  static double distanceKm(double lat1, double lng1, double lat2, double lng2) {
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(lat2 - lat1);
    final dLng = rad(lng2 - lng1);
    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLng / 2), 2);
    return 2 * earthRadiusKm * math.asin(math.min(1, math.sqrt(a)));
  }

  /// Rounds a precise point to the centre of its stored-precision cell.
  static ApproxLocation approximate(double lat, double lng) {
    final hash = encode(lat, lng, storedPrecision);
    final box = decode(hash);
    return ApproxLocation(hash, box.centerLat, box.centerLng);
  }

  static double _wrapLng(double lng) {
    if (lng > 180) return lng - 360;
    if (lng < -180) return lng + 360;
    return lng;
  }
}

class GeoBox {
  const GeoBox(this.latMin, this.latMax, this.lngMin, this.lngMax);
  final double latMin, latMax, lngMin, lngMax;
  double get centerLat => (latMin + latMax) / 2;
  double get centerLng => (lngMin + lngMax) / 2;
}

class ApproxLocation {
  const ApproxLocation(this.geohash, this.lat, this.lng);
  final String geohash;
  final double lat;
  final double lng;
}

/// "Under 1 km", "1.5 km", "12 km".
String formatDistance(double km) {
  if (km < 1) return 'Under 1 km';
  if (km < 10) {
    final rounded = (km * 2).round() / 2;
    final text = rounded == rounded.roundToDouble()
        ? rounded.toStringAsFixed(0)
        : rounded.toStringAsFixed(1);
    return '$text km';
  }
  return '${km.round()} km';
}
