import 'package:equatable/equatable.dart';
import 'package:latlong2/latlong.dart';

import 'package:hinse/src/features/lobby/domain/models/game_state.dart';

/// A player in a HINSE match.
class Player extends Equatable {
  final String id;
  final String displayName;
  final PlayerRole role;
  final bool isHost;
  final bool isCaught;
  /// 6-digit Catch Code shown to Hiders; entered by Seekers to confirm a tag.
  final String? catchCode;
  final double? latitude;
  final double? longitude;
  final DateTime? lastLocationUpdate;
  final DateTime joinedAt;
  final bool isOnline;

  const Player({
    required this.id,
    required this.displayName,
    required this.role,
    this.isHost = false,
    this.isCaught = false,
    this.catchCode,
    this.latitude,
    this.longitude,
    this.lastLocationUpdate,
    required this.joinedAt,
    this.isOnline = true,
  });

  /// Last known GPS position, if available.
  LatLng? get lastLocation {
    if (latitude == null || longitude == null) return null;
    return LatLng(latitude!, longitude!);
  }

  /// Whether this player's location is stale (no update in the last 60s).
  bool get locationIsStale {
    if (lastLocationUpdate == null) return true;
    return DateTime.now().difference(lastLocationUpdate!).inSeconds > 60;
  }

  Player copyWith({
    String? id,
    String? displayName,
    PlayerRole? role,
    bool? isHost,
    bool? isCaught,
    String? catchCode,
    double? latitude,
    double? longitude,
    DateTime? lastLocationUpdate,
    DateTime? joinedAt,
    bool? isOnline,
  }) {
    return Player(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      isHost: isHost ?? this.isHost,
      isCaught: isCaught ?? this.isCaught,
      catchCode: catchCode ?? this.catchCode,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      lastLocationUpdate: lastLocationUpdate ?? this.lastLocationUpdate,
      joinedAt: joinedAt ?? this.joinedAt,
      isOnline: isOnline ?? this.isOnline,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'displayName': displayName,
      'role': role.index,
      'isHost': isHost,
      'isCaught': isCaught,
      'catchCode': catchCode,
      'latitude': latitude,
      'longitude': longitude,
      'lastLocationUpdate': lastLocationUpdate?.millisecondsSinceEpoch,
      'joinedAt': joinedAt.millisecondsSinceEpoch,
      'isOnline': isOnline,
    };
  }

  factory Player.fromJson(Map<String, dynamic> json) {
    return Player(
      id: json['id'] as String,
      displayName: json['displayName'] as String,
      role: PlayerRole.values[json['role'] as int],
      isHost: json['isHost'] as bool? ?? false,
      isCaught: json['isCaught'] as bool? ?? false,
      catchCode: json['catchCode'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      lastLocationUpdate: json['lastLocationUpdate'] != null
          ? DateTime.fromMillisecondsSinceEpoch(
              json['lastLocationUpdate'] as int,
            )
          : null,
      joinedAt: DateTime.fromMillisecondsSinceEpoch(json['joinedAt'] as int),
      isOnline: json['isOnline'] as bool? ?? true,
    );
  }

  @override
  List<Object?> get props => [
        id,
        displayName,
        role,
        isHost,
        isCaught,
        catchCode,
        latitude,
        longitude,
        lastLocationUpdate,
        joinedAt,
        isOnline,
      ];
}