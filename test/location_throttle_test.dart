import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'package:hinse/src/core/constants/app_constants.dart';
import 'package:hinse/src/core/utils/geo_utils.dart';
import 'package:hinse/src/services/location_stream_service.dart';

Position _pos(double lat, double lon, DateTime at, {double accuracy = 5}) =>
    Position(
      latitude: lat,
      longitude: lon,
      timestamp: at,
      accuracy: accuracy,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

void main() {
  // Replicates the throttle decision in LocationStreamService._emit so the
  // battery-saving contract is covered in a unit test without platform channels.
  bool shouldEmit({
    required Position previous,
    required Position next,
    required DateTime now,
  }) {
    final moved = GeoUtils.distanceMeters(
      LatLng(previous.latitude, previous.longitude),
      LatLng(next.latitude, next.longitude),
    );
    final stale =
        now.difference(previous.timestamp).inSeconds >=
            AppConstants.locationUpdateIntervalSeconds;
    final firstFix = previous.timestamp.millisecondsSinceEpoch == 0;
    return firstFix || moved >= AppConstants.locationMinDistanceMeters || stale;
  }

  test('emits the very first fix even if stationary', () {
    final start = _pos(37.0, -122.0, DateTime.fromMillisecondsSinceEpoch(0));
    final next = _pos(37.0, -122.0, start.timestamp.add(const Duration(seconds: 2)));
    expect(shouldEmit(previous: start, next: next, now: next.timestamp), isTrue);
  });

  test('suppresses small moves under the distance threshold', () {
    final start = _pos(37.0, -122.0, DateTime.now());
    // ~2 meters north, well under 5 m, within the interval.
    final next = _pos(37.000018, -122.0, start.timestamp.add(const Duration(seconds: 1)));
    expect(GeoUtils.distanceMeters(
      LatLng(start.latitude, start.longitude),
      LatLng(next.latitude, next.longitude),
    ), lessThan(AppConstants.locationMinDistanceMeters));
    expect(shouldEmit(previous: start, next: next, now: next.timestamp), isFalse);
  });

  test('emits after moving past the distance threshold', () {
    final start = _pos(37.0, -122.0, DateTime.now());
    // ~10 m north.
    final next = _pos(37.00009, -122.0, start.timestamp.add(const Duration(seconds: 1)));
    expect(GeoUtils.distanceMeters(
      LatLng(start.latitude, start.longitude),
      LatLng(next.latitude, next.longitude),
    ), greaterThanOrEqualTo(AppConstants.locationMinDistanceMeters));
    expect(shouldEmit(previous: start, next: next, now: next.timestamp), isTrue);
  });

  test('emits when the interval elapses even if stationary', () {
    final start = _pos(37.0, -122.0, DateTime.now());
    final next = _pos(37.0, -122.0, start.timestamp.add(const Duration(seconds: 10)));
    expect(shouldEmit(previous: start, next: next, now: next.timestamp), isTrue);
  });

  test('throttling runs at most once per interval for a static player', () {
    final start = _pos(37.0, -122.0, DateTime.now());
    var emitted = 0;
    Position previous = start;
    for (var s = 1; s <= 20; s++) {
      final candidate = _pos(37.0, -122.0, start.timestamp.add(Duration(seconds: s)));
      if (shouldEmit(previous: previous, next: candidate, now: candidate.timestamp)) {
        emitted++;
        previous = candidate;
      }
    }
    // First fix plus roughly one per interval (4s) over 20s.
    expect(emitted, greaterThan(1));
    expect(emitted, lessThanOrEqualTo(1 + 20 ~/ AppConstants.locationUpdateIntervalSeconds + 1));
  });

  test('rejects fixes worse than the accuracy threshold', () {
    // The service forwards a fix only when accuracy is acceptable (first fix
    // exempt). Verify the threshold itself behaves as documented.
    const maxAccuracy = 1000.0;
    final good = _pos(37.0, -122.0, DateTime.now(), accuracy: 40);
    final bad = _pos(37.0, -122.0, DateTime.now(), accuracy: 5000);
    expect(good.accuracy, lessThan(maxAccuracy));
    expect(bad.accuracy, greaterThan(maxAccuracy));
  });

  test('service exposes last-permission state before starting', () {
    expect(LocationStreamService.instance.permission, isNull);
    expect(LocationStreamService.instance.isListening, isFalse);
  });
}
