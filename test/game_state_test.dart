import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:hinse/src/core/utils/code_generator.dart';
import 'package:hinse/src/core/utils/geo_utils.dart';
import 'package:hinse/src/features/lobby/domain/models/game_room.dart';
import 'package:hinse/src/features/lobby/domain/models/game_settings.dart';
import 'package:hinse/src/features/lobby/domain/models/game_state.dart';
import 'package:hinse/src/features/lobby/domain/models/player.dart';

void main() {
  GameSettings settings({double radius = 300}) => GameSettings(
        playZoneCenterLatitude: 37.7749,
        playZoneCenterLongitude: -122.4194,
        playZoneRadiusMeters: radius,
        headStartSeconds: 1,
        matchDurationSeconds: 600,
        pingIntervalMinutes: 1,
        numSeekers: 1,
        numHiders: 2,
      );

  List<Player> players({String hostId = 'host', String? hostCode}) => [
        Player(
          id: hostId,
          displayName: 'Host',
          role: PlayerRole.seeker,
          isHost: true,
          catchCode: hostCode,
          joinedAt: DateTime(2026, 1, 1),
        ),
        Player(
          id: 'h1',
          displayName: 'H1',
          role: PlayerRole.hider,
          catchCode: '123456',
          joinedAt: DateTime(2026, 1, 1)),
        Player(
          id: 'h2',
          displayName: 'H2',
          role: PlayerRole.hider,
          catchCode: '654321',
          joinedAt: DateTime(2026, 1, 1)),
      ];

  List<Player> defaultPlayers() => players();

  GameRoom room({GamePhase phase = GamePhase.lobby, List<Player>? players}) =>
      GameRoom(
        id: 'ABC123',
        hostId: 'host',
        displayName: 'Host',
        players: players ?? defaultPlayers(),
        settings: settings(),
        phase: phase,
        createdAt: DateTime(2026, 1, 1),
      );

  group('GameRoom', () {
    test('counts active hiders and hides caught ones', () {
      final r = room(
        players: [
          ...players().where((p) => p.id != 'h1'),
          Player(
            id: 'h1',
            displayName: 'H1',
            role: PlayerRole.hider,
            isCaught: true,
            joinedAt: DateTime(2026, 1, 1),
          ),
        ],
      );
      expect(r.hiders.length, 2);
      expect(r.activeHiders.length, 1);
      expect(r.remainingHiders, 1);
    });

    test('round-trips through JSON', () {
      final r = room(phase: GamePhase.activeGame);
      final restored = GameRoom.fromJson(r.toJson());
      expect(restored.id, r.id);
      expect(restored.phase, GamePhase.activeGame);
      expect(restored.players.length, r.players.length);
      expect(restored.settings.playZoneRadiusMeters, 300);
    });

    test('copyWith replaces only provided fields', () {
      final r = room();
      final updated = r.copyWith(phase: GamePhase.gameOver, winner: MatchWinner.hiders);
      expect(updated.phase, GamePhase.gameOver);
      expect(updated.winner, MatchWinner.hiders);
      expect(updated.id, r.id);
      expect(updated.settings, r.settings);
    });
  });

  group('Player', () {
    test('lastLocation is null without coordinates', () {
      final p = Player(
        id: 'x',
        displayName: 'X',
        role: PlayerRole.hider,
        joinedAt: DateTime(2026, 1, 1),
      );
      expect(p.lastLocation, isNull);
      expect(p.locationIsStale, isTrue);
    });

    test('copyWith keeps identity when fields omitted', () {
      final p = players().first;
      final copy = p.copyWith(isCaught: true);
      expect(copy.id, p.id);
      expect(copy.isCaught, isTrue);
      expect(copy.role, p.role);
    });
  });

  group('GameSettings', () {
    test('effective radius shrinks when enabled', () {
      final base = settings();
      expect(base.effectiveRadiusMeters, 300);
      final shrunk = base.copyWith(
        shrinkingZoneEnabled: true,
        shrinkTargetRadiusMeters: 100,
      );
      expect(shrunk.effectiveRadiusMeters, 100);
    });

    test('JSON round-trip preserves radius and ping interval', () {
      final s = settings();
      final restored = GameSettings.fromJson(s.toJson());
      expect(restored.playZoneRadiusMeters, 300);
      expect(restored.pingIntervalMinutes, 1);
      expect(restored.headStartSeconds, 1);
    });
  });

  group('CodeGenerator', () {
    test('room code uses 6 unambiguous characters', () {
      final allowed = RegExp(r'^[A-HJ-NP-Z2-9]{6}$');
      for (var i = 0; i < 200; i++) {
        expect(CodeGenerator.generateRoomCode(), allowed.hasMatch);
      }
    });

    test('catch code is 6 digits', () {
      final allowed = RegExp(r'^\d{6}$');
      for (var i = 0; i < 200; i++) {
        expect(CodeGenerator.generateCatchCode(), allowed.hasMatch);
      }
    });
  });

  group('GeoUtils', () {
    test('haversine is symmetric and zero for identical points', () {
      const a = LatLng(37.7749, -122.4194);
      const b = LatLng(37.7849, -122.4194); // ~1.11 km north
      expect(GeoUtils.distanceMeters(a, a), 0);
      expect(GeoUtils.distanceMeters(a, b),
          closeTo(GeoUtils.distanceMeters(b, a), 1e-6));
      expect(GeoUtils.distanceMeters(a, b), greaterThan(1000));
      expect(GeoUtils.isWithinZone(a, a, 10), isTrue);
      expect(GeoUtils.isWithinZone(b, a, 100), isFalse);
    });
  });

  test('phase enum matches the documented state machine order', () {
    expect(GamePhase.values, [
      GamePhase.lobby,
      GamePhase.headStart,
      GamePhase.activeGame,
      GamePhase.gameOver,
    ]);
  });
}
