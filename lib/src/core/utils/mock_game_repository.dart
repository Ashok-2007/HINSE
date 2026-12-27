
import 'package:latlong2/latlong.dart';

import 'package:hinse/src/core/utils/code_generator.dart';
import 'package:hinse/src/core/utils/play_zone.dart';
import 'package:hinse/src/features/lobby/domain/models/game_room.dart';
import 'package:hinse/src/features/lobby/domain/models/game_settings.dart';
import 'package:hinse/src/features/lobby/domain/models/player.dart';
import 'package:hinse/src/features/lobby/domain/models/game_state.dart';
import 'package:hinse/src/features/lobby/domain/models/catch_event.dart';

/// Debug-only, in-memory stand-in for the Firestore backend.
///
/// It implements the state transitions described by the game state machine
/// (LOBBY -> HEAD_START -> ACTIVE_GAME -> GAME_OVER) and produces deterministic
/// fake positions, so the ping timer, shrinking zone and catch-code flow can be
/// exercised before wiring up live database listeners.
class MockGameRepository {
  MockGameRepository._();

  static final MockGameRepository instance = MockGameRepository._();

  GameRoom? _room;
  int _tick = 0;

  GameRoom? get room => _room;

  /// Creates a room, registering [host] as the host and adding hiders/seekers
  /// according to [settings]. Returns the room in [GamePhase.lobby].
  GameRoom createRoom({
    required String hostId,
    required String displayName,
    required GameSettings settings,
  }) {
    final now = DateTime.now();
    final players = <Player>[
      Player(
        id: hostId,
        displayName: displayName,
        role: PlayerRole.seeker,
        isHost: true,
        joinedAt: now,
      ),
    ];
    // Seed the configured hiders with codes so the catch flow works out of
    // the box in mock mode. Seekers beyond the host join on demand.
    for (var i = 0; i < settings.numHiders; i++) {
      players.add(
        Player(
          id: 'hider_${i + 1}',
          displayName: 'Hider ${i + 1}',
          role: PlayerRole.hider,
          catchCode: CodeGenerator.generateCatchCode(),
          joinedAt: now,
        ),
      );
    }
    _room = GameRoom(
      id: 'DEMO${_roomIndex++}',
      hostId: hostId,
      displayName: displayName,
      players: players,
      settings: settings,
      phase: GamePhase.lobby,
      createdAt: now,
    );
    return _room!;
  }

  /// Test hook: backdates the active-game start so ticks fire immediately.
  void setStartedAtForTest(DateTime startedAt) {
    final current = _room;
    if (current == null || current.phase != GamePhase.activeGame) return;
    _room = current.copyWith(startedAt: startedAt);
  }

  /// Joins a room with the given [role]; throws if the room is not in lobby.
  Player joinRoom({
    required String playerId,
    required String displayName,
    required PlayerRole role,
  }) {
    final current = _room;
    if (current == null) {
      throw StateError('No room created');
    }
    if (current.phase != GamePhase.lobby) {
      throw StateError('Room is not open for joining');
    }
    final now = DateTime.now();
    final player = Player(
      id: playerId,
      displayName: displayName,
      role: role,
      joinedAt: now,
    );
    _room = current.copyWith(players: [...current.players, player]);
    return player;
  }

  /// Advances LOBBY -> HEAD_START and records when the phase began.
  void startHeadStart() {
    _require(GamePhase.lobby);
    _room = _room!.copyWith(phase: GamePhase.headStart);
  }

  /// Advances HEAD_START -> ACTIVE_GAME.
  void startActiveGame() {
    _require(GamePhase.headStart);
    final startedAt = DateTime.now();
    _room = _room!.copyWith(
      phase: GamePhase.activeGame,
      startedAt: startedAt,
    );
  }

  /// Ends the match and resolves the winner.
  void endGame({MatchWinner? winner}) {
    final current = _room;
    if (current == null) return;
    final resolvedWinner = winner ??
        (current.remainingHiders == 0 ? MatchWinner.seekers : MatchWinner.hiders);
    _room = current.copyWith(
      phase: GamePhase.gameOver,
      endedAt: DateTime.now(),
      winner: resolvedWinner,
    );
  }

  /// Clears all player positions and catch codes, and ends the match, as
  /// required by the privacy/safety rules.
  void clearLiveDataAndEnd() {
    final current = _room;
    if (current == null) return;
    final resolvedWinner = current.remainingHiders == 0
        ? MatchWinner.seekers
        : MatchWinner.hiders;
    _room = current.copyWith(
      players: current.players
          .map((p) => p.copyWith(latitude: null, longitude: null))
          .toList(),
      catchLog: const [],
      phase: GamePhase.gameOver,
      endedAt: DateTime.now(),
      winner: resolvedWinner,
    );
  }

  /// Simulates a catch: marks the hider caught and logs the event.
  void catchHider({
    required String seekerId,
    required String hiderId,
    required String catchCodeUsed,
  }) {
    final current = _room;
    if (current == null) return;
    final hider = current.players.where((p) => p.id == hiderId).firstOrNull;
    if (hider == null || hider.isCaught) return;
    final event = CatchEvent(
      id: 'catch_${DateTime.now().microsecondsSinceEpoch}',
      seekerId: seekerId,
      hiderId: hiderId,
      catchCodeUsed: catchCodeUsed,
      caughtAt: DateTime.now(),
    );
    _room = current.copyWith(
      players: current.players
          .map((p) => p.id == hiderId ? p.copyWith(isCaught: true) : p)
          .toList(),
      catchLog: [...current.catchLog, event],
    );
    if (_room!.remainingHiders == 0 && _room!.phase == GamePhase.activeGame) {
      endGame();
    }
  }

  /// Returns the player's next mock GPS position, drifting slowly from their
  /// last known location (or the zone center for new players).
  LatLng nextMockPosition(Player player) {
    final center = PlayZone.fromSettings(_room!.settings).center;
    final last = player.lastLocation ?? center;
    final jitter = 25.0 + (_tick % 7) * 5.0;
    _tick++;
    final latOffset = ((_tick % 3) - 1) * jitter / 111000.0;
    final lonOffset = ((_tick % 5) - 2) * jitter / (111000.0 * 5);
    return LatLng(
      (last.latitude + latOffset).clamp(-90.0, 90.0),
      (last.longitude + lonOffset).clamp(-180.0, 180.0),
    );
  }

  /// A random position inside the play zone for "other hider" mock players.
  LatLng randomPositionInZone() {
    final zone = PlayZone.fromSettings(_room!.settings);
    final r = zone.radiusMeters * 0.8;
    final angle = _tick * 2.399963229728653;
    _tick++;
    final d = r * (_tick % 100) / 100;
    return LatLng(
      zone.center.latitude + d * 0.000009 * (angle % 6.28) / 6.28,
      zone.center.longitude + d * 0.000012,
    );
  }

  void _require(GamePhase phase) {
    if (_room == null) throw StateError('No room created');
    if (_room!.phase != phase) {
      throw StateError('Expected phase ${phase.name}, got ${_room!.phase.name}');
    }
  }

  int _roomIndex = 0;
}