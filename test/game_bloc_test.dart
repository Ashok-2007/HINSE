import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hinse/src/services/location_service.dart';

import 'package:hinse/src/core/utils/mock_game_repository.dart';
import 'package:hinse/src/features/game/bloc/game_bloc.dart';
import 'package:hinse/src/features/lobby/domain/models/game_settings.dart';
import 'package:hinse/src/features/lobby/domain/models/game_state.dart';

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

/// Fast settings so the state machine can be driven without waiting.
GameSettings _settings({int pingMinutes = 1}) => GameSettings(
      playZoneCenterLatitude: 37.7749,
      playZoneCenterLongitude: -122.4194,
      playZoneRadiusMeters: 300,
      headStartSeconds: 1,
      matchDurationSeconds: 100000,
      pingIntervalMinutes: pingMinutes,
      numSeekers: 1,
      numHiders: 2,
    );

/// Minimal in-memory geolocator platform for tests. Provides a broadcast
/// stream that emits a synthetic fix on [emitFix] so the GameBloc location
/// bridge can be verified without a device.
class _FakeGeolocatorPlatform extends GeolocatorPlatform {
  final _controller = StreamController<Position>.broadcast();

  void emitFix(Position position) => _controller.add(position);

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;

  @override
  Future<LocationPermission> requestPermission() async =>
      LocationPermission.whileInUse;

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      _controller.stream;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeGeolocatorPlatform fakePlatform;

  setUpAll(() {
    // Replace the geolocator platform with an in-memory fake so the tracking
    // tests don't require devices/platform channels.
    fakePlatform = _FakeGeolocatorPlatform();
    GeolocatorPlatform.instance = fakePlatform;
  });

  late MockGameRepository repo;
  late GameBloc bloc;

  setUp(() {
    repo = MockGameRepository.instance;
    bloc = GameBloc(repository: repo);
  });

  tearDown(() => bloc.dispose());

  test('starts in LOBBY and transitions through the state machine', () {
    bloc.startMatch(
      hostId: 'host',
      hostName: 'Host',
      settings: _settings(),
    );
    expect(bloc.room!.phase, GamePhase.lobby);
    expect(bloc.room!.hostId, 'host');
    expect(bloc.room!.players.any((p) => p.id == 'host'), isTrue);

    bloc.beginHeadStart();
    expect(bloc.room!.phase, GamePhase.headStart);

    bloc.releaseSeekers();
    expect(bloc.room!.phase, GamePhase.activeGame);
    expect(bloc.room!.startedAt, isNotNull);
  });

  test('pings generate fading pins with a 6-digit code for hiders', () {
    bloc.startMatch(
      hostId: 'host',
      hostName: 'Host',
      settings: _settings(pingMinutes: 1),
    );
    bloc.beginHeadStart();
    bloc.releaseSeekers();

    // Advance the match clock by a second so the first ping fires, then tick.
    final started = bloc.room!.startedAt!;
    repo.setStartedAtForTest(started.subtract(const Duration(seconds: 2)));
    bloc.tick();
    final pings = bloc.visiblePings['host'] ?? const [];
    expect(pings, isNotEmpty);
    expect(pings.first.hiderName, isNotEmpty);
    expect(pings.first.exact, isNot(isNull));
    expect(pings.first.age.inSeconds, lessThanOrEqualTo(10));

    final hider = bloc.room!.activeHiders.first;
    expect(hider.catchCode, isNotNull);
    expect(RegExp(r'^\d{6}$').hasMatch(hider.catchCode!), isTrue);
  });

  test('catch requires the correct code and marks the hider caught', () {
    bloc.startMatch(
      hostId: 'host',
      hostName: 'Host',
      settings: _settings(),
    );
    bloc.beginHeadStart();
    bloc.releaseSeekers();
    final hider = bloc.room!.activeHiders.first;
    expect(bloc.submitCatch(seekerId: 'host', hiderId: hider.id, code: '000000'),
        isFalse);

    expect(bloc.submitCatch(
      seekerId: 'host',
      hiderId: hider.id,
      code: hider.catchCode!,
    ), isTrue);
    expect(bloc.room!.activeHiders.length,
        bloc.room!.hiders.length - 1);
    expect(bloc.room!.catchLog.length, 1);
  });

  test('endMatch clears live location and catch log', () async {
    bloc.startMatch(
      hostId: 'host',
      hostName: 'Host',
      settings: _settings(),
    );
    bloc.beginHeadStart();
    bloc.releaseSeekers();
    final hider = bloc.room!.activeHiders.first;
    bloc.submitCatch(
      seekerId: 'host',
      hiderId: hider.id,
      code: hider.catchCode!,
    );
    // Seed a live position so the privacy clearing path is exercised.
    bloc.publishLocation(hider.id, 37.78, -122.42);
    expect(bloc.room!.players.where((p) => p.latitude != null), isNotEmpty);

    bloc.endMatch();
    expect(bloc.room!.phase, GamePhase.gameOver);
    expect(bloc.room!.players.every((p) => p.latitude == null), isTrue,
        reason: 'all live coordinates should be cleared');
    expect(bloc.room!.catchLog, isEmpty);
    await bloc.stopTracking();
  });

  test('startTracking publishes fixes into the room', () async {
    bloc.startMatch(
      hostId: 'host',
      hostName: 'Host',
      settings: _settings(),
    );
    await bloc.startTracking(playerId: 'host');
    await Future<void>.delayed(Duration.zero);

    // Emit a synthetic fix through the fake geolocator platform; the GameBloc
    // location bridge should publish it into the room.
    fakePlatform.emitFix(pos(37.78, -122.42, DateTime.now()));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final host = bloc.room!.players.firstWhere((p) => p.id == 'host');
    expect(host.latitude, 37.78);
    expect(host.longitude, -122.42);
    expect(host.lastLocationUpdate, isNotNull);

    await bloc.stopTracking();
  });

  test('dispose cancels the location subscription safely', () async {
    final localBloc = GameBloc(locationService: LocationService.instance);
    localBloc.startMatch(
      hostId: 'host',
      hostName: 'Host',
      settings: _settings(),
    );
    await localBloc.startTracking(playerId: 'host');
    await Future<void>.delayed(Duration.zero);
    localBloc.dispose();
    // Emitting after dispose must not throw or notify.
    fakePlatform.emitFix(pos(37.9, -122.5, DateTime.now()));
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });

  test('join adds a player to the lobby room', () {
    bloc.startMatch(
      hostId: 'host',
      hostName: 'Host',
      settings: _settings(),
    );
    final before = bloc.room!.players.length;
    bloc.join(
      playerId: 'p1',
      displayName: 'Joiner',
      role: PlayerRole.hider,
    );
    expect(bloc.room!.players.length, before + 1);
    expect(bloc.room!.players.last.id, 'p1');
  });
}
