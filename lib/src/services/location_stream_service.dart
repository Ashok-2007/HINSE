import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'package:hinse/src/core/constants/app_constants.dart';
import 'package:hinse/src/core/utils/app_logger.dart';
import 'package:hinse/src/core/utils/geo_utils.dart';

/// Throttled, foreground/background GPS stream provider.
///
/// Responsibilities:
/// - Ensures location services and permissions are granted (foreground and,
///   where the platform supports it, background/always).
/// - Emits fixes at most once every [AppConstants.locationUpdateIntervalSeconds]
///   and only after moving [AppConstants.locationMinDistanceMeters], which is
///   the main battery saver while players run with the screen locked.
/// - Reports permission/service state so the UI can prompt the user.
class LocationStreamService {
  LocationStreamService._();

  static final LocationStreamService instance = LocationStreamService._();

  /// Maximum accuracy (meters) accepted for a match position.
  static const double _maxAcceptedAccuracyMeters =
      AppConstants.minAcceptedLocationAccuracyMeters;

  StreamSubscription<Position>? _subscription;
  Position _lastPosition = Position(
    latitude: 0,
    longitude: 0,
    timestamp: DateTime.fromMillisecondsSinceEpoch(0),
    accuracy: 0,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );

  bool _listening = false;
  bool get isListening => _listening;

  LocationPermission? _lastPermission;
  LocationPermission? get permission => _lastPermission;

  /// True when background ("always") location is granted.
  bool get backgroundLocationAllowed =>
      _lastPermission == LocationPermission.always;

  /// Subscribes to a throttled position stream.
  ///
  /// [onFix] is called for every emitted position with its [LatLng] and
  /// [accuracy] in meters. Calling twice replaces the previous subscription.
  /// Test seam: injects the geolocator-backed stream factory so unit tests can
  /// simulate fixes without platform channels. Defaults to the real geolocator.
  Stream<Position> Function({
    required void Function(Position) onPosition,
    required LocationSettings settings,
  })? positionStreamFactory;

  Future<void> start({
    required void Function(LatLng point, double accuracyMeters) onFix,
    LocationAccuracy accuracy = LocationAccuracy.medium,
  }) async {
    if (_listening) return;

    if (!await Geolocator.isLocationServiceEnabled()) {
      AppLogger.w('Location services are disabled on the device');
      throw const LocationServiceDisabledException();
    }

    final permission = await _ensurePermission();
    if (!permission) {
      AppLogger.w('Location permission denied');
      throw PermissionDeniedException();
    }
    _listening = true;

    // Built dynamically because accuracy varies per call; the other fields
    // are the battery-saving constants.
    final settings = LocationSettings(
      accuracy: accuracy,
      distanceFilter: AppConstants.locationMinDistanceMeters.round(),
      timeLimit: const Duration(
        seconds: AppConstants.locationUpdateIntervalSeconds,
      ),
    );

    final Stream<Position> stream;
    if (positionStreamFactory != null) {
      stream = positionStreamFactory!(
        onPosition: (position) => _emit(position, onFix),
        settings: settings,
      );
    } else {
      stream = Geolocator.getPositionStream(locationSettings: settings);
    }

    _subscription = stream.listen(
      (position) => _emit(position, onFix),
      onError: (Object e) {
        AppLogger.w('Location stream error: $e');
        _listening = false;
      },
      cancelOnError: true,
    );
  }

  Future<bool> _ensurePermission() async {
    final checked = await Geolocator.checkPermission();
    if (checked == LocationPermission.denied ||
        checked == LocationPermission.deniedForever) {
      return false;
    }
    final permission = checked == LocationPermission.denied
        ? await Geolocator.requestPermission()
        : checked;
    _lastPermission = permission;
    return permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
  }

  void _emit(Position position, void Function(LatLng, double) onFix) {
    // Use the fix timestamp for throttling so behavior is deterministic and
    // matches the sensor cadence rather than wall-clock arrival.
    final now = position.timestamp;
    final moved = GeoUtils.distanceMeters(
      LatLng(_lastPosition.latitude, _lastPosition.longitude),
      LatLng(position.latitude, position.longitude),
    );
    final stale = now.difference(_lastPosition.timestamp).inSeconds >=
        AppConstants.locationUpdateIntervalSeconds;

    // Reject fixes that are too inaccurate to be meaningful for live match
    // play. The first fix is forwarded even if the initial accuracy is poor so
    // the UI has a position to show.
    final poorAccuracy =
        position.accuracy > _maxAcceptedAccuracyMeters &&
            _lastPosition.timestamp.millisecondsSinceEpoch != 0;

    // Always emit the very first fix, then throttle by distance and time.
    final firstFix = _lastPosition.timestamp.millisecondsSinceEpoch == 0;
    if (poorAccuracy) return;
    if (!firstFix && moved < AppConstants.locationMinDistanceMeters && !stale) {
      return;
    }
    final point = LatLng(position.latitude, position.longitude);
    _lastPosition = position;
    onFix(point, position.accuracy);
  }

  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
    _listening = false;
  }

  /// Requests background/always location on platforms that support it.
  ///
  /// Returns true when 'always' is (or becomes) granted. On iOS this requires
  /// the `UIBackgroundModes: location` capability and Android requires the
  /// `ACCESS_BACKGROUND_LOCATION` permission declared in the manifest.
  Future<bool> requestBackgroundLocation() async {
    final permission = await Geolocator.checkPermission();
    _lastPermission = permission;
    // geolocator exposes a single permission level. 'always' is granted on
    // Android via the background-location prompt and on iOS via the
    // "Allow Always" option; re-check after the user enables it in Settings.
    return permission == LocationPermission.always;
  }

  /// Restores the last known fix quickly when the app resumes from background.
  Future<Position?> getLastKnownPosition() async {
    try {
      return await Geolocator.getLastKnownPosition();
    } catch (e) {
      AppLogger.w('Could not get last known position: $e');
      return null;
    }
  }
}

/// Thrown when location services are unavailable or permission is denied.
class LocationServiceDisabledException implements Exception {
  const LocationServiceDisabledException();
  @override
  String toString() => 'Location services are disabled';
}

/// Thrown when the user denies location permission.
class PermissionDeniedException implements Exception {
  const PermissionDeniedException();
  @override
  String toString() => 'Location permission was denied';
}
/// Extension exposing the throttling constants used by the stream, handy for
/// tests/debugging without reaching into private state.
extension LocationThrottle on LocationStreamService {
  /// Distance (meters) before a new fix is forwarded.
  double get minDistanceMeters => AppConstants.locationMinDistanceMeters;

  /// Seconds between forwarded fixes for a stationary player.
  int get updateIntervalSeconds =>
      AppConstants.locationUpdateIntervalSeconds;
}
