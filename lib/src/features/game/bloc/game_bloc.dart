import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:hinse/src/core/constants/app_constants.dart';
import 'package:hinse/src/core/utils/mock_game_repository.dart';
import 'package:hinse/src/features/lobby/domain/models/game_room.dart';
import 'package:hinse/src/features/lobby/domain/models/game_settings.dart';
import 'package:hinse/src/features/lobby/domain/models/game_state.dart';

import 'package:latlong2/latlong.dart';

import 'package:hinse/src/core/utils/app_logger.dart';
import 'package:hinse/src/services/location_service.dart';


/// Owns the in-memory match state for the current session and mirrors it into
/// a [GameRoom]. All real-time behaviour (phase clock, ping scheduling,
/// location ticks, shrinking zone, catch resolution) is implemented here so the
/// UI can be tested before a backend is connected.
class GameBloc extends ChangeNotifier {
  GameBloc({
    MockGameRepository? repository,
    LocationService? locationService,
  })  : _repository = repository ?? MockGameRepository.instance,
        _locationService = locationService ?? LocationService.instance;

  final MockGameRepository _repository;
  final LocationService _locationService;
  StreamSubscription<LatLng>? _locationSub;

  /// Live pings currently visible on Seeker maps: seekerId -> pings.
  final Map<String, List<Pin>> _pinsBySeeker = <String, List<Pin>>{};

  bool _running = false;
  bool _disposed = false;
  Timer? _phaseTimer;
  Timer? _pingTimer;
  Timer? _locationTimer;
  int _pingTick = 0;
  final Map<String, DateTime> _phaseEnteredAtById = <String, DateTime>{};

  GameRoom? _room;

  GameRoom? get room => _room;
  bool get isRunning => _running;

  /// Live pings currently visible on Seeker maps: seekerId -> pings.
  Map<String, List<Pin>> get visiblePings => _pinsBySeeker.map(
        (k, v) => MapEntry(k, List<Pin>.unmodifiable(v)),
      );

  /// Countdown remaining in the current phase, or null in lobby/game over.
  Duration? get phaseRemaining {
    final room = _room;
    if (room == null) return null;
    final entered = _phaseEnteredAtById[room.id];
    if (entered == null) return null;
    switch (room.phase) {
      case GamePhase.headStart:
        final total = room.settings.headStartSeconds;
        final left = total - DateTime.now().difference(entered).inSeconds;
        return left > 0 ? Duration(seconds: left) : Duration.zero;
      case GamePhase.activeGame:
        final total = room.settings.matchDurationSeconds;
        final elapsed =
            DateTime.now().difference(room.startedAt ?? entered).inSeconds;
        final left = total - elapsed;
        return left > 0 ? Duration(seconds: left) : Duration.zero;
      case GamePhase.lobby:
      case GamePhase.gameOver:
        return null;
    }
  }

  /// Countdown until the next ping for an active match.
  Duration? get secondsUntilNextPing {
    final room = _room;
    if (room == null || room.phase != GamePhase.activeGame) return null;
    final pingSeconds = room.settings.pingIntervalMinutes * 60;
    final started = room.startedAt ?? DateTime.now();
    final elapsed = DateTime.now().difference(started).inSeconds;
    final into = elapsed % pingSeconds;
    return Duration(seconds: pingSeconds - into);
  }

  /// Subscribes the live location stream into the room. Safe to call once;
  /// re-subscribing replaces the previous subscription. In mock mode the app
  /// does not have a backend, so real fixes are still forwarded to the room.
  void attachLocationStream(String playerId) {
    _locationSub?.cancel();
    _locationSub = _locationService.locationStream.listen((point) {
      if (_disposed || _room == null) return;
      publishLocation(playerId, point.latitude, point.longitude);
    });
  }

  /// Starts real GPS tracking for [playerId] and optionally enables background
  /// mode (keeps sharing with the app locked, with an ongoing notification).
  Future<void> startTracking({
    required String playerId,
    bool useBackground = false,
  }) async {
    await _locationService.start(
      useBackground: useBackground,
      onFix: (point, accuracy) {
        publishLocation(playerId, point.latitude, point.longitude);
      },
    );
    attachLocationStream(playerId);
  }

  /// Stops GPS and cancels the ongoing notification when a match ends.
  Future<void> stopTracking() async {
    await _locationService.stop();
  }

  /// Starts a new match from the lobby, registering [hostName] as the host.
  void startMatch({
    required String hostId,
    required String hostName,
    required GameSettings settings,
  }) {
    _room = _repository.createRoom(
      hostId: hostId,
      displayName: hostName,
      settings: settings,
    );
    _phaseEnteredAtById[_room!.id] = DateTime.now();
    _pinsBySeeker.clear();
    _pingTick = 0;
    _running = true;
    _startLocationTicking();
    _notify();
    // Start real GPS for the host; fixes are published into the room. In mock
    // mode the UI also overlays simulated movement so the map is testable.
    _locationService
        .start()
        .then((_) => attachLocationStream(hostId))
        .catchError((Object e) => AppLogger.w('Could not start GPS: $e'));
  }

  /// Joins the current mock room as [role]; used by the join flow.
  void join({
    required String playerId,
    required String displayName,
    required PlayerRole role,
  }) {
    if (_room == null) {
      throw StateError('No room to join');
    }
    _repository.joinRoom(
      playerId: playerId,
      displayName: displayName,
      role: role,
    );
    _room = _repository.room;
    _running = true;
    _startLocationTicking();
  }

  /// Host releases Seekers: LOBBY -> HEAD_START.
  void beginHeadStart() {
    _requireLobby();
    _repository.startHeadStart();
    _room = _repository.room;
    _phaseEnteredAtById[_room!.id] = DateTime.now();
    _startPhaseTicking();
    _notify();
  }

  /// Seekers are released: HEAD_START -> ACTIVE_GAME.
  void releaseSeekers() {
    _requireHeadStart();
    _repository.startActiveGame();
    _room = _repository.room;
    _phaseEnteredAtById[_room!.id] = _room!.startedAt ?? DateTime.now();
    _startPhaseTicking();
    _schedulePing();
    _startLocationTicking();
    _notify();
  }

  /// Simulates a Seeker catching a Hider by entering the 6-digit code.
  /// Returns true when the code matches and the hider was caught.
  bool submitCatch({
    required String seekerId,
    required String hiderId,
    required String code,
  }) {
    final room = _room;
    if (room == null || room.phase != GamePhase.activeGame) return false;
    final hider = room.players.where((p) => p.id == hiderId).firstOrNull;
    if (hider == null || hider.isCaught || hider.role != PlayerRole.hider) {
      return false;
    }
    if (hider.catchCode != code) return false;
    _repository.catchHider(
      seekerId: seekerId,
      hiderId: hiderId,
      catchCodeUsed: code,
    );
    _room = _repository.room;
    _pinsBySeeker.remove(seekerId);
    if (_room!.isGameOver) {
      _stopTicking();
      _running = false;
    }
    _notify();
    return true;
  }

  /// Host ends the match early, clearing live location data (privacy rule).
  void endMatch() {
    _repository.clearLiveDataAndEnd();
    _room = _repository.room;
    _phaseEnteredAtById.remove(_room!.id);
    _pinsBySeeker.clear();
    _stopTicking();
    _running = false;
    // Privacy rule: stop GPS and clear the ongoing notification when the match ends.
    _locationService.stop().then((_) {}).catchError((Object e) {});
    _notify();
  }

  /// Applies host-edited settings (before the match starts) so the live map
  /// uses the configured zone and timers.
  void updateSettings(GameSettings settings) {
    final room = _room;
    if (room == null) return;
    _room = room.copyWith(settings: settings);
    _notify();
  }

  /// Publishes a location update for [playerId] (real or mocked).
  void publishLocation(String playerId, double lat, double lon) {
    final room = _room;
    if (room == null) return;
    _room = room.copyWith(
      players: room.players
          .map((p) => p.id == playerId
              ? p.copyWith(
                  latitude: lat,
                  longitude: lon,
                  lastLocationUpdate: DateTime.now(),
                )
              : p)
          .toList(),
    );
    _notify();
  }

  /// Pushes the current user's position into the room (called by the UI when
  /// the location stream emits).
  void updateMyLocation(String playerId, LatLng position) {
    publishLocation(playerId, position.latitude, position.longitude);
  }

  /// Called by the UI tick / timers to advance the state machine.
  void tick() {
    final room = _room;
    if (room == null) return;
    switch (room.phase) {
      case GamePhase.lobby:
      case GamePhase.gameOver:
        return;
      case GamePhase.headStart:
        final entered = _phaseEnteredAtById[room.id];
        if (entered != null &&
            DateTime.now().difference(entered).inSeconds >=
                room.settings.headStartSeconds) {
          releaseSeekers();
        }
        return;
      case GamePhase.activeGame:
        if (_room!.remainingHiders == 0) {
          endMatch();
          return;
        }
        if (DateTime.now().difference(_room!.startedAt!).inSeconds >=
            _room!.settings.matchDurationSeconds) {
          endMatch();
          return;
        }
        if (_shouldPing(_room!)) {
          _emitPing(_room!);
        }
        _advanceFakeSeekers();
        break;
    }
  }

  bool _shouldPing(GameRoom room) {
    final pingSeconds = room.settings.pingIntervalMinutes * 60;
    final started = room.startedAt ?? DateTime.now();
    final elapsed = DateTime.now().difference(started).inSeconds;
    final into = elapsed % pingSeconds;
    return into < 1;
  }

  void _emitPing(GameRoom room) {
    _pingTick++;
    final seekers = room.seekers.where((s) => !s.isCaught).toList();
    if (seekers.isEmpty) return;
    final hiders = room.activeHiders;
    for (final seeker in seekers) {
      final hider = hiders.isEmpty ? null : hiders[_pingTick % hiders.length];
      if (hider == null) continue;
      final pin = Pin(
        hiderId: hider.id,
        hiderName: hider.displayName,
        position: hider.lastLocation ?? _repository.randomPositionInZone(),
        exact: _pingTick.isEven, // alternate exact pins and search circles
        emittedAt: DateTime.now(),
      );
      _pinsBySeeker.putIfAbsent(seeker.id, () => <Pin>[]).add(pin);
      _pinsBySeeker[seeker.id] = _pinsBySeeker[seeker.id]!
          .where((p) => !p.isExpired)
          .toList();
    }
    _notify();
  }

  void _advanceFakeSeekers() {
    final room = _room;
    if (room == null) return;
    final fake = room.players
        .where((p) => p.role == PlayerRole.seeker && !p.isHost)
        .toList();
    if (fake.isEmpty) return;
    final moved = fake.map((s) {
      final pos = _repository.randomPositionInZone();
      return s.copyWith(
        latitude: pos.latitude,
        longitude: pos.longitude,
        lastLocationUpdate: DateTime.now(),
      );
    }).toList();
    _room = room.copyWith(players: [...room.players, ...moved]);
  }

  void _startLocationTicking() {
    _locationTimer?.cancel();
    _locationTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => tick(),
    );
  }

  void _startPhaseTicking() {
    _phaseTimer?.cancel();
    _phaseTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _notify(),
    );
  }

  void _schedulePing() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(
      Duration(seconds: _room?.settings.pingIntervalMinutes ?? 2 * 60),
      (_) => tick(),
    );
  }

  void _stopTicking() {
    _phaseTimer?.cancel();
    _phaseTimer = null;
    _locationTimer?.cancel();
    _locationTimer = null;
    _pingTimer?.cancel();
    _pingTimer = null;
  }

  void _requireLobby() {
    if (_room == null || _room!.phase != GamePhase.lobby) {
      throw StateError('Match is not in the lobby');
    }
  }

  void _requireHeadStart() {
    if (_room == null || _room!.phase != GamePhase.headStart) {
      throw StateError('Match is not in the head start');
    }
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _stopTicking();
    _locationSub?.cancel();
    _locationSub = null;
    super.dispose();
  }
}

/// A pinged position on a Seeker's map.
class Pin {
  const Pin({
    required this.hiderId,
    required this.hiderName,
    required this.position,
    required this.exact,
    required this.emittedAt,
  });

  final String hiderId;
  final String hiderName;
  final LatLng position;
  final bool exact;

  /// When the pin was emitted (server timestamp equivalent).
  final DateTime emittedAt;

  /// Pings fade after [AppConstants.pingFadeSeconds].
  bool get isExpired =>
      DateTime.now().difference(emittedAt) >
      const Duration(seconds: AppConstants.pingFadeSeconds);

  Duration get age => DateTime.now().difference(emittedAt);

  @override
  String toString() =>
      'Pin($hiderName, exact: $exact, age: ${age.inSeconds}s)';
}
