import 'package:equatable/equatable.dart';

import 'game_state.dart';

import 'catch_event.dart';
import 'game_settings.dart';
import 'player.dart';

/// A HINSE match room, identified by a 6-character room code.
class GameRoom extends Equatable {
  final String id; // 6-character room code
  final String hostId;
  final String displayName;
  final List<Player> players;
  final GameSettings settings;
  final GamePhase phase;
  final DateTime createdAt;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final MatchWinner? winner;
  final List<CatchEvent> catchLog;

  const GameRoom({
    required this.id,
    required this.hostId,
    required this.displayName,
    required this.players,
    required this.settings,
    this.phase = GamePhase.lobby,
    required this.createdAt,
    this.startedAt,
    this.endedAt,
    this.winner,
    this.catchLog = const [],
  });

  /// The host player, if present in [players].
  Player? get host {
    for (final p in players) {
      if (p.id == hostId) return p;
    }
    return null;
  }

  List<Player> get hiders =>
      players.where((p) => p.role == PlayerRole.hider).toList();
  List<Player> get seekers =>
      players.where((p) => p.role == PlayerRole.seeker).toList();

  /// Hiders that have not yet been caught.
  List<Player> get activeHiders => hiders.where((p) => !p.isCaught).toList();

  int get remainingHiders => activeHiders.length;

  bool get isGameOver => phase == GamePhase.gameOver;
  bool get isActive => phase == GamePhase.activeGame;

  GameRoom copyWith({
    String? id,
    String? hostId,
    String? displayName,
    List<Player>? players,
    GameSettings? settings,
    GamePhase? phase,
    DateTime? createdAt,
    DateTime? startedAt,
    DateTime? endedAt,
    MatchWinner? winner,
    List<CatchEvent>? catchLog,
  }) {
    return GameRoom(
      id: id ?? this.id,
      hostId: hostId ?? this.hostId,
      displayName: displayName ?? this.displayName,
      players: players ?? this.players,
      settings: settings ?? this.settings,
      phase: phase ?? this.phase,
      createdAt: createdAt ?? this.createdAt,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      winner: winner ?? this.winner,
      catchLog: catchLog ?? this.catchLog,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'hostId': hostId,
      'displayName': displayName,
      'players': players.map((p) => p.toJson()).toList(),
      'settings': settings.toJson(),
      'phase': phase.index,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'startedAt': startedAt?.millisecondsSinceEpoch,
      'endedAt': endedAt?.millisecondsSinceEpoch,
      'winner': winner?.index,
      'catchLog': catchLog.map((e) => e.toJson()).toList(),
    };
  }

  factory GameRoom.fromJson(Map<String, dynamic> json) {
    return GameRoom(
      id: json['id'] as String,
      hostId: json['hostId'] as String,
      displayName: json['displayName'] as String,
      players: (json['players'] as List)
          .map((e) => Player.fromJson(e as Map<String, dynamic>))
          .toList(),
      settings: GameSettings.fromJson(
        json['settings'] as Map<String, dynamic>,
      ),
      phase: GamePhase.values[json['phase'] as int],
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        json['createdAt'] as int,
      ),
      startedAt: json['startedAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(json['startedAt'] as int)
          : null,
      endedAt: json['endedAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(json['endedAt'] as int)
          : null,
      winner: json['winner'] != null
          ? MatchWinner.values[json['winner'] as int]
          : null,
      catchLog: (json['catchLog'] as List? ?? [])
          .map((e) => CatchEvent.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  @override
  List<Object?> get props => [
        id,
        hostId,
        displayName,
        players,
        settings,
        phase,
        createdAt,
        startedAt,
        endedAt,
        winner,
        catchLog,
      ];
}