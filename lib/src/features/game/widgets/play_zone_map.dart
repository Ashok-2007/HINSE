import 'package:material_ui/material_ui.dart';

import 'package:flutter_map/flutter_map.dart';
import 'package:hinse/src/features/lobby/domain/models/game_room.dart';
import 'package:hinse/src/features/lobby/domain/models/game_settings.dart';
import 'package:hinse/src/features/game/bloc/game_bloc.dart';
import 'package:hinse/src/features/lobby/domain/models/game_state.dart';
import 'package:hinse/src/features/lobby/domain/models/player.dart';

/// Map widget that renders the circular play zone, the user's GPS dot,
/// opponent dots (based on role/visibility rules) and ping markers.
/// Pure presentation; all state comes from [GameRoom] and the pin list.
class PlayZoneMap extends StatelessWidget {
  const PlayZoneMap({
    super.key,
    required this.settings,
    required this.room,
    required this.pings,
    this.isSeeker = false,
  });

  final GameSettings settings;
  final GameRoom room;
  final List<Pin> pings;
  final bool isSeeker;

  @override
  Widget build(BuildContext context) {
    final center = settings.playZoneCenter;
    final zoom = _zoomForRadius(settings.playZoneRadiusMeters);

    return FlutterMap(
      options: MapOptions(
        initialCenter: center,
        initialZoom: zoom,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.hinse',
        ),
        CircleLayer(
          circles: [
            CircleMarker(
              point: center,
              radius: settings.playZoneRadiusMeters,
              color: Colors.blue.withValues(alpha: 0.15),
              borderColor: Colors.blue,
              borderStrokeWidth: 2,
            ),
            if (settings.shrinkingZoneEnabled)
              CircleMarker(
                point: center,
                radius: settings.effectiveRadiusMeters,
                color: Colors.orange.withValues(alpha: 0.12),
                borderColor: Colors.orange,
                borderStrokeWidth: 2,
              ),
          ],
        ),
        MarkerLayer(
          markers: [
            for (final p in pings)
              Marker(
                point: p.position,
                width: 40,
                height: 40,
                child: Icon(
                  p.exact ? Icons.location_pin : Icons.gps_fixed,
                  color: p.exact ? Colors.red : Colors.orange,
                  size: p.exact ? 32 : 24,
                ),
              ),
            for (final player in _visiblePlayers)
              if (player.lastLocation != null && !player.isCaught)
                Marker(
                  point: player.lastLocation!,
                  width: 30,
                  height: 30,
                  child: Icon(
                    player.role == PlayerRole.hider
                        ? Icons.person
                        : Icons.search,
                    color: player.role == PlayerRole.hider
                        ? Colors.green
                        : Colors.purple,
                    size: 24,
                  ),
                ),
          ],
        ),
      ],
    );
  }

  /// Seekers only see hiders during an active ping; hiders see teammates and
  /// their own dot. The current user's dot is always visible.
  List<Player> get _visiblePlayers {
    final seeker = isSeeker;
    return room.players.where((p) {
      if (p.isCaught) return false;
      if (p.id == room.hostId) return true;
      if (p.role == PlayerRole.seeker) return !seeker;
      return !seeker;
    }).toList();
  }

  /// Rough zoom so a radius circle fills a good part of the screen.
  static double _zoomForRadius(double radiusMeters) {
    if (radiusMeters <= 100) return 17;
    if (radiusMeters <= 500) return 16;
    if (radiusMeters <= 2000) return 14;
    if (radiusMeters <= 10000) return 12;
    return 10;
  }
}