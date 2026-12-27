import 'package:flutter/foundation.dart';

import 'package:hinse/src/features/lobby/domain/models/game_room.dart';
import 'package:hinse/src/features/lobby/domain/models/game_settings.dart';


/// Minimal in-app logger used instead of print().
class AppLogger {
  AppLogger._();

  static void init() => debugPrint('HINSE initialized');

  static void d(String message) {
    if (kDebugMode) debugPrint('[HINSE] $message');
  }

  static void w(String message) {
    if (kDebugMode) debugPrint('[HINSE:WARN] $message');
  }

  static void e(String message, [Object? error]) {
    if (kDebugMode) debugPrint('[HINSE:ERROR] $message $error');
  }

  /// Defaults used when the host hasn't specified a zone yet.
  static GameSettings defaultSettings() => const GameSettings(
        playZoneCenterLatitude: 37.7749,
        playZoneCenterLongitude: -122.4194,
        playZoneRadiusMeters: 300,
        headStartSeconds: 60,
        matchDurationSeconds: 900,
        pingIntervalMinutes: 2,
      );

  /// Convenience accessor on a room.
  static String describe(GameRoom room) =>
      '${room.phase.name} — ${room.players.length} players — '
      '${room.settings.playZoneRadiusMeters}m zone';
}