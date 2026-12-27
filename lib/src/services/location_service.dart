import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'package:hinse/src/core/utils/app_logger.dart';

import 'package:hinse/src/services/location_stream_service.dart';
import 'package:hinse/src/services/notification_service.dart';

/// Manages foreground + background GPS updates for the active match.
///
/// Step 3 implementation:
/// - Requests foreground permission and, when supported, background/always
///   permission so players keep sharing location with the app locked.
/// - Runs a throttled stream (5 m / 4 s) to save battery.
/// - Shows an ongoing foreground-service notification while running so players
///   can lock their phones and keep running (see [NotificationService]).
/// - Emits [locationStream] for the game layer and reports [isRunning].
/// - Stops cleanly on match end and cancels the ongoing notification
///   (privacy rule).
///
/// Background tracking additionally needs platform permissions/capabilities;
/// see the platform config notes (Android manifest permissions and iOS
/// `UIBackgroundModes: location` / NSLocationAlways usage description).
class LocationService extends ChangeNotifier {
  LocationService._();

  static final LocationService instance = LocationService._();

  final LocationStreamService _gps = LocationStreamService.instance;

  bool _isRunning = false;
  bool get isRunning => _isRunning;

  bool _hasForegroundPermission = false;
  bool get hasForegroundPermission => _hasForegroundPermission;

  bool _backgroundMode = false;
  /// Whether background ("always"/while-in-use-with-background) tracking is on.
  bool get backgroundMode => _backgroundMode;

  final StreamController<LatLng> _locationController =
      StreamController<LatLng>.broadcast();
  Stream<LatLng> get locationStream => _locationController.stream;


  bool _disposed = false;

  /// Starts GPS tracking.
  ///
  /// When [useBackground] is true the location stream is subscribed with
  /// background permission and an ongoing foreground notification is shown.
  Future<void> start({
    bool useBackground = false,
    void Function(LatLng point, double accuracyMeters)? onFix,
  }) async {
    if (_isRunning) return;

    if (!_hasForegroundPermission) {
      final granted = await _ensurePermission();
      if (!granted) return;
      _hasForegroundPermission = true;
    }

    _backgroundMode = useBackground;
    if (useBackground) {
      // Best-effort: request always/background where supported. Failure is not
      // fatal — foreground tracking still works.
      await _gps.requestBackgroundLocation();
      _backgroundMode = _gps.backgroundLocationAllowed;
    }

    _isRunning = true;
    notifyListeners();

    if (useBackground) {
      try {
        await NotificationService.instance.showOngoingNotification();
      } catch (e) {
        AppLogger.w('Could not show ongoing notification: $e');
      }
    }

    await _gps.start(
      accuracy: LocationAccuracy.medium,
      onFix: (point, accuracy) {
        _safeAdd(point);
        onFix?.call(point, accuracy);
      },
    );
  }

  Future<bool> _ensurePermission() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return false;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      _hasForegroundPermission = permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always;
      return _hasForegroundPermission;
    } catch (e) {
      AppLogger.w('Could not check location: $e');
      return false;
    }
  }

  void _safeAdd(LatLng point) {
    if (_disposed) return;
    if (!_locationController.isClosed) _locationController.add(point);
  }

  /// Pauses emission but keeps the underlying subscription; used when a match
  /// ends so we can stop the foreground service notification promptly.
  Future<void> stop() async {
    await _gps.stop();
    try {
      await NotificationService.instance.cancelOngoingNotification();
    } catch (e) {
      AppLogger.w('Could not cancel ongoing notification: $e');
    }
    _isRunning = false;
    _backgroundMode = false;
    notifyListeners();
  }

  /// Returns the last known position immediately (useful on app resume).
  Future<LatLng?> lastKnownPosition() async {
    final position = await _gps.getLastKnownPosition();
    if (position == null) return null;
    return LatLng(position.latitude, position.longitude);
  }

  @override
  void dispose() {
    _disposed = true;
    _locationController.close();
    super.dispose();
  }
}