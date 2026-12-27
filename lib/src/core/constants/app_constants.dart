/// Central constants for the HINSE app.
class AppConstants {
  AppConstants._();

  /// Length of the human-readable room code players type to join.
  static const int roomCodeLength = 6;

  /// Length of the 6-digit Catch Code a Seeker enters to confirm a tag.
  static const int catchCodeLength = 6;

  /// Seconds a Hider ping remains visible on a Seeker's map before fading.
  static const int pingFadeSeconds = 10;

  /// Default throttled GPS update interval (seconds) to save battery.
  static const int locationUpdateIntervalSeconds = 4;

  /// Minimum distance change (meters) before emitting a new location update.
  static const double locationMinDistanceMeters = 5.0;

  /// Default head start duration (seconds) before seekers are released.
  static const int defaultHeadStartSeconds = 60;

  /// Default total match duration (seconds).
  static const int defaultMatchDurationSeconds = 900; // 15 minutes

  /// Default ping interval (minutes): 1, 2, or 5.
  static const int defaultPingIntervalMinutes = 2;

  /// Default play zone radius (meters).
  static const double defaultPlayZoneRadiusMeters = 300.0;

  /// Firestore collection for active game rooms.
  static const String firestoreRoomsCollection = 'game_rooms';

  /// Firestore sub-collection for player location updates within a room.
  static const String playerLocationsSubcollection = 'player_locations';
  /// Minimum accuracy (meters) accepted from a GPS fix before it is forwarded
  /// to the match. Weaker fixes are still used for local display but flagged.
  static const double minAcceptedLocationAccuracyMeters = 1000;

  /// Whether the app should request background ("always") location on start.
  /// Requires manifest/Info.plist permissions (see README notes).
  static const bool requestBackgroundLocation = true;
}
