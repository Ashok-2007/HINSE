import 'dart:math';

import 'package:latlong2/latlong.dart';

/// Geospatial helpers for the play zone and distance checks.
class GeoUtils {
  GeoUtils._();

  /// Earth's mean radius in meters.
  static const double _earthRadiusMeters = 6371000.0;

  /// Haversine distance between two [LatLng] points in meters.
  static double distanceMeters(LatLng a, LatLng b) {
    final lat1 = a.latitude * pi / 180;
    final lat2 = b.latitude * pi / 180;
    final dLat = (b.latitude - a.latitude) * pi / 180;
    final dLon = (b.longitude - a.longitude) * pi / 180;

    final h = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2);

    return 2 * _earthRadiusMeters * asin(sqrt(h));
  }

  /// Whether [point] lies within [radiusMeters] of [center].
  static bool isWithinZone(LatLng point, LatLng center, double radiusMeters) {
    return distanceMeters(point, center) <= radiusMeters;
  }
}
