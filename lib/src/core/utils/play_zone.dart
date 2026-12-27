import 'package:latlong2/latlong.dart';

import 'package:hinse/src/core/utils/geo_utils.dart';
import 'package:hinse/src/features/lobby/domain/models/game_settings.dart';

/// Thrown when a requested play-zone center or radius is invalid.
class InvalidZoneException implements Exception {
  final String message;
  const InvalidZoneException(this.message);

  @override
  String toString() => message;
}

/// Validated play-zone definition used by the lobby and live map.
class PlayZone {
  const PlayZone({
    required this.center,
    required this.radiusMeters,
  });

  factory PlayZone.fromSettings(GameSettings settings) {
    if (settings.playZoneRadiusMeters <= 0) {
      throw const InvalidZoneException('Play zone radius must be positive');
    }
    return PlayZone(
      center: LatLng(
        settings.playZoneCenterLatitude,
        settings.playZoneCenterLongitude,
      ),
      radiusMeters: settings.playZoneRadiusMeters,
    );
  }

  final LatLng center;
  final double radiusMeters;

  /// Whether [point] is inside the zone (uses the haversine distance).
  bool contains(LatLng point) =>
      GeoUtils.isWithinZone(point, center, radiusMeters);

  @override
  String toString() => 'PlayZone(center: $center, radius: $radiusMeters m)';
}
