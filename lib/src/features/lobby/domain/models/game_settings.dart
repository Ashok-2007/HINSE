import 'package:equatable/equatable.dart';
import 'package:latlong2/latlong.dart';

/// Host-configured rules for a match.
class GameSettings extends Equatable {
  final double playZoneCenterLatitude;
  final double playZoneCenterLongitude;
  final double playZoneRadiusMeters;
  final bool shrinkingZoneEnabled;
  final double? shrinkTargetRadiusMeters;
  final int? shrinkDurationSeconds;
  final int headStartSeconds;
  final int matchDurationSeconds;
  /// Ping interval in minutes: 1, 2, or 5.
  final int pingIntervalMinutes;
  final int numSeekers;
  final int numHiders;
  final bool infectionModeEnabled;
  final bool safetyConsentGiven;

  const GameSettings({
    required this.playZoneCenterLatitude,
    required this.playZoneCenterLongitude,
    required this.playZoneRadiusMeters,
    this.shrinkingZoneEnabled = false,
    this.shrinkTargetRadiusMeters,
    this.shrinkDurationSeconds,
    this.headStartSeconds = 60,
    this.matchDurationSeconds = 900,
    this.pingIntervalMinutes = 2,
    this.numSeekers = 1,
    this.numHiders = 4,
    this.infectionModeEnabled = false,
    this.safetyConsentGiven = false,
  });

  /// Play zone center as a [LatLng] for flutter_map.
  LatLng get playZoneCenter =>
      LatLng(playZoneCenterLatitude, playZoneCenterLongitude);

  /// Radius after shrinking completes, or the current radius if shrinking is off.
  double get effectiveRadiusMeters =>
      shrinkingZoneEnabled && shrinkTargetRadiusMeters != null
          ? shrinkTargetRadiusMeters!
          : playZoneRadiusMeters;

  GameSettings copyWith({
    double? playZoneCenterLatitude,
    double? playZoneCenterLongitude,
    double? playZoneRadiusMeters,
    bool? shrinkingZoneEnabled,
    double? shrinkTargetRadiusMeters,
    int? shrinkDurationSeconds,
    int? headStartSeconds,
    int? matchDurationSeconds,
    int? pingIntervalMinutes,
    int? numSeekers,
    int? numHiders,
    bool? infectionModeEnabled,
    bool? safetyConsentGiven,
  }) {
    return GameSettings(
      playZoneCenterLatitude:
          playZoneCenterLatitude ?? this.playZoneCenterLatitude,
      playZoneCenterLongitude:
          playZoneCenterLongitude ?? this.playZoneCenterLongitude,
      playZoneRadiusMeters: playZoneRadiusMeters ?? this.playZoneRadiusMeters,
      shrinkingZoneEnabled: shrinkingZoneEnabled ?? this.shrinkingZoneEnabled,
      shrinkTargetRadiusMeters:
          shrinkTargetRadiusMeters ?? this.shrinkTargetRadiusMeters,
      shrinkDurationSeconds:
          shrinkDurationSeconds ?? this.shrinkDurationSeconds,
      headStartSeconds: headStartSeconds ?? this.headStartSeconds,
      matchDurationSeconds: matchDurationSeconds ?? this.matchDurationSeconds,
      pingIntervalMinutes: pingIntervalMinutes ?? this.pingIntervalMinutes,
      numSeekers: numSeekers ?? this.numSeekers,
      numHiders: numHiders ?? this.numHiders,
      infectionModeEnabled: infectionModeEnabled ?? this.infectionModeEnabled,
      safetyConsentGiven: safetyConsentGiven ?? this.safetyConsentGiven,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'playZoneCenterLatitude': playZoneCenterLatitude,
      'playZoneCenterLongitude': playZoneCenterLongitude,
      'playZoneRadiusMeters': playZoneRadiusMeters,
      'shrinkingZoneEnabled': shrinkingZoneEnabled,
      'shrinkTargetRadiusMeters': shrinkTargetRadiusMeters,
      'shrinkDurationSeconds': shrinkDurationSeconds,
      'headStartSeconds': headStartSeconds,
      'matchDurationSeconds': matchDurationSeconds,
      'pingIntervalMinutes': pingIntervalMinutes,
      'numSeekers': numSeekers,
      'numHiders': numHiders,
      'infectionModeEnabled': infectionModeEnabled,
      'safetyConsentGiven': safetyConsentGiven,
    };
  }

  factory GameSettings.fromJson(Map<String, dynamic> json) {
    return GameSettings(
      playZoneCenterLatitude:
          (json['playZoneCenterLatitude'] as num).toDouble(),
      playZoneCenterLongitude:
          (json['playZoneCenterLongitude'] as num).toDouble(),
      playZoneRadiusMeters: (json['playZoneRadiusMeters'] as num).toDouble(),
      shrinkingZoneEnabled: json['shrinkingZoneEnabled'] as bool? ?? false,
      shrinkTargetRadiusMeters:
          (json['shrinkTargetRadiusMeters'] as num?)?.toDouble(),
      shrinkDurationSeconds: json['shrinkDurationSeconds'] as int?,
      headStartSeconds: json['headStartSeconds'] as int? ?? 60,
      matchDurationSeconds: json['matchDurationSeconds'] as int? ?? 900,
      pingIntervalMinutes: json['pingIntervalMinutes'] as int? ?? 2,
      numSeekers: json['numSeekers'] as int? ?? 1,
      numHiders: json['numHiders'] as int? ?? 4,
      infectionModeEnabled: json['infectionModeEnabled'] as bool? ?? false,
      safetyConsentGiven: json['safetyConsentGiven'] as bool? ?? false,
    );
  }

  @override
  List<Object?> get props => [
        playZoneCenterLatitude,
        playZoneCenterLongitude,
        playZoneRadiusMeters,
        shrinkingZoneEnabled,
        shrinkTargetRadiusMeters,
        shrinkDurationSeconds,
        headStartSeconds,
        matchDurationSeconds,
        pingIntervalMinutes,
        numSeekers,
        numHiders,
        infectionModeEnabled,
        safetyConsentGiven,
      ];
}