import 'package:geolocator/geolocator.dart';

import '../core/geo.dart';

class LocationException implements Exception {
  const LocationException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Reads the device location once, at low accuracy, and rounds it to an approximate cell.
class LocationService {
  Future<ApproxLocation> currentApproximate() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationException('Location is turned off. Turn it on, or pick your town instead.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      throw const LocationException('Location permission was not given. Pick your town instead.');
    }
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return Geo.approximate(position.latitude, position.longitude);
    } catch (_) {
      throw const LocationException('Couldn\'t find your location. Try again, or pick your town.');
    }
  }
}
