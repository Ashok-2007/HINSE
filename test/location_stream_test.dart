import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'package:hinse/src/core/constants/app_constants.dart';
import 'package:hinse/src/services/location_stream_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    GeolocatorPlatform.instance = _FakeGeolocatorPlatform();
  });

  Position pos(double lat, double lon, DateTime at, {double accuracy = 5}) =>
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

  test('forwards throttled fixes through the stream factory', () async {
    final controller = StreamController<Position>.broadcast();
    final service = LocationStreamService.instance;
    service.positionStreamFactory = ({
      required onPosition,
      required settings,
    }) {
      return controller.stream;
    };

    final fixes = <LatLng>[];
    await service.start(
      accuracy: LocationAccuracy.medium,
      onFix: (point, accuracy) => fixes.add(point),
    );

    final t0 = DateTime.now();
    controller.add(pos(37.0, -122.0, t0)); // first fix
    await Future<void>.delayed(Duration.zero);
    controller.add(pos(37.000018, -122.0, t0.add(const Duration(seconds: 1)))); // small, dropped
    controller.add(pos(37.00009, -122.0, t0.add(const Duration(seconds: 1)))); // >5m, forwarded
    await Future<void>.delayed(Duration.zero);
    controller.add(pos(37.00009, -122.0, t0.add(const Duration(seconds: 10))));
    await Future<void>.delayed(Duration.zero);
    // The 10s gap exceeds the 4s throttle interval, so the stationary fix is
    // re-emitted to keep the live map fresh.
    expect(fixes, hasLength(3));
    expect(fixes.first, const LatLng(37.0, -122.0));
    expect(fixes[1], const LatLng(37.00009, -122.0));
    expect(fixes[2], const LatLng(37.00009, -122.0));

    await service.stop();
    await controller.close();
    service.positionStreamFactory = null;
  });

  test('stop clears the listening flag so it can restart', () async {
    await LocationStreamService.instance.stop();
    LocationStreamService.instance.positionStreamFactory = null;
    final controller = StreamController<Position>.broadcast();
    final service = LocationStreamService.instance;
    service.positionStreamFactory = ({
      required onPosition,
      required settings,
    }) {
      return controller.stream;
    };

    final fixes = <LatLng>[];
    await service.start(onFix: (point, _) => fixes.add(point));
    expect(service.isListening, isTrue);
    await service.stop();
    expect(service.isListening, isFalse);

    await service.start(onFix: (point, _) => fixes.add(point));
    controller.add(pos(37.0, -122.0, DateTime.now()));
    await Future<void>.delayed(Duration.zero);
    expect(fixes, isNotEmpty);
    await service.stop();
    await controller.close();
    service.positionStreamFactory = null;
  });

  test('start is idempotent and stop resets the stream for restart', () async {
    final controller = StreamController<Position>.broadcast();
    final service = LocationStreamService.instance;
    service.positionStreamFactory = ({
      required onPosition,
      required settings,
    }) {
      return controller.stream;
    };

    final fixes = <LatLng>[];
    await service.start(onFix: (point, _) => fixes.add(point));
    // Second start should return immediately without double-subscribing.
    await service.start(onFix: (point, _) => fixes.add(point));

    controller.add(pos(0.0, 0.0, DateTime.now()));
    await Future<void>.delayed(Duration.zero);
    expect(fixes, hasLength(1));

    await service.stop();
    expect(service.isListening, isFalse);
    // The subscription is cancelled on stop, so further fixes from the
    // controller are not delivered to the forwarding callback.
    controller.add(pos(0.0, 0.0, DateTime.now().add(const Duration(seconds: 1))));
    await Future<void>.delayed(Duration.zero);
    expect(fixes, hasLength(1));

    await controller.close();
    service.positionStreamFactory = null;
  });

  test('exposes throttle constants for debugging/UI', () {
    final service = LocationStreamService.instance;
    expect(service.minDistanceMeters, AppConstants.locationMinDistanceMeters);
    expect(service.updateIntervalSeconds,
        AppConstants.locationUpdateIntervalSeconds);
  });

  test('uses the configured distance and interval settings', () async {
    await LocationStreamService.instance.stop();
    LocationStreamService.instance.positionStreamFactory = null;
    final controller = StreamController<Position>.broadcast();
    final service = LocationStreamService.instance;
    LocationSettings? captured;
    service.positionStreamFactory = ({
      required onPosition,
      required settings,
    }) {
      captured = settings;
      return controller.stream;
    };

    await service.start(
      onFix: (_, __) {},
      accuracy: LocationAccuracy.high,
    );
    expect(captured, isNotNull, reason: 'factory should be invoked');
    expect(captured!.distanceFilter,
        AppConstants.locationMinDistanceMeters.round());
    expect(captured!.timeLimit,
        const Duration(seconds: AppConstants.locationUpdateIntervalSeconds));

    await service.stop();
    await controller.close();
    service.positionStreamFactory = null;
  });
}

/// Minimal in-memory geolocator platform; replaces the default plugin so tests
/// don't require a device or platform channels.
class _FakeGeolocatorPlatform extends GeolocatorPlatform {
  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;

  @override
  Future<LocationPermission> requestPermission() async =>
      LocationPermission.whileInUse;
}
