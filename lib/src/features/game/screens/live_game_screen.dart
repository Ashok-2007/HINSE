import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:hinse/src/core/constants/app_constants.dart';
import 'package:hinse/src/features/game/bloc/game_bloc.dart';
import 'package:provider/provider.dart';
import 'package:hinse/src/features/game/widgets/play_zone_map.dart';
import 'package:hinse/src/features/lobby/domain/models/game_room.dart';
import 'package:hinse/src/features/lobby/domain/models/game_state.dart';
import 'package:hinse/src/features/lobby/domain/models/player.dart';

import 'package:latlong2/latlong.dart';

import 'package:hinse/src/services/location_service.dart';

/// Live game map screen: role-based views, play-zone circle, own GPS dot,
/// ping countdown, catch code for hiders, and catch/arrest for seekers.
class LiveGameScreen extends StatelessWidget {
  const LiveGameScreen({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context) {
    final bloc = context.watch<GameBloc>();
    final room = bloc.room;
    if (room == null) {
      return const Scaffold(body: Center(child: Text('No room')));
    }
    final meId =
        room.players.isEmpty ? 'unknown' : room.players.first.id;

    return Scaffold(
      appBar: AppBar(
        title: Text('Room $roomId'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Tick game state',
            onPressed: () => bloc.tick(),
          ),
        ],
      ),
      body: Column(
        children: [
          _StatusBar(room: room, bloc: bloc),
          _LocationSync(
            bloc: bloc,
            room: room,
            playerId: meId,
            useBackground: room.phase == GamePhase.activeGame,
          ),
          Expanded(
            child: PlayZoneMap(
              settings: room.settings,
              room: room,
              pings: bloc.visiblePings[room.hostId] ?? const <Pin>[],
            ),
          ),
          _RoleControls(room: room, bloc: bloc),
        ],
      ),
    );
  }
}

/// Subscribes to the [LocationService] stream and publishes each fix to the
/// active room (mock mode replaces real GPS with simulated positions).
class _LocationSync extends StatefulWidget {
  const _LocationSync({
    required this.bloc,
    required this.room,
    required this.playerId,
    this.useBackground = false,
  });

  final GameBloc bloc;
  final GameRoom room;
  final String playerId;
  final bool useBackground;

  @override
  State<_LocationSync> createState() => _LocationSyncState();
}

class _LocationSyncState extends State<_LocationSync> {
  StreamSubscription<LatLng>? _sub;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  void _subscribe() {
    _sub?.cancel();
    if (widget.bloc.room?.players.any((p) => p.id == widget.playerId) != true) {
      return;
    }
    // Subscribe so real fixes published by LocationService reach the room.
    _sub = LocationService.instance.locationStream.listen((point) {
      if (mounted) {
        widget.bloc.updateMyLocation(widget.playerId, point);
      }
    });
    if (!_started) {
      _started = true;
      // Start (or restart) the GPS service with background permission during
      // an active match so players can lock their phones.
      widget.bloc.startTracking(
        playerId: widget.playerId,
        useBackground: widget.useBackground,
      );
    }
  }

  @override
  void didUpdateWidget(covariant _LocationSync oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playerId != widget.playerId ||
        oldWidget.useBackground != widget.useBackground) {
      _subscribe();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.room, required this.bloc});

  final GameRoom room;
  final GameBloc bloc;

  @override
  Widget build(BuildContext context) {
    final remaining = bloc.phaseRemaining;
    final ping = bloc.secondsUntilNextPing;
    return Container(
      width: double.infinity,
      color: Theme.of(context).colorScheme.primaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        spacing: 16,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('Phase: ${room.phase.name}',
              style: Theme.of(context).textTheme.titleSmall),
          if (remaining != null)
            Text('Time: ${_formatDuration(remaining)}'),
          if (room.phase == GamePhase.activeGame && ping != null)
            Text('Next ping in ${_formatDuration(ping)}'),
          if (room.phase == GamePhase.activeGame)
            Text('Hiders left: ${room.remainingHiders}'),
          if (room.winner != null)
            Text(
              'Winner: ${room.winner == MatchWinner.seekers ? 'Seekers' : 'Hiders'}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
        ],
      ),
    );
  }

  String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }
}

class _RoleControls extends StatelessWidget {
  const _RoleControls({required this.room, required this.bloc});

  final GameRoom room;
  final GameBloc bloc;

  @override
  Widget build(BuildContext context) {
    final me = room.players.first;
    final isSeeker = me.role == PlayerRole.seeker && !me.isCaught;
    final isHider = me.role == PlayerRole.hider && !me.isCaught;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          if (isHider)
            _CatchCodeChip(code: me.catchCode ?? '------'),
          if (isSeeker)
            _CatchPanel(room: room, bloc: bloc, seekerId: me.id),
          if (room.phase == GamePhase.headStart)
            const Text('Head start in progress — seekermap locked'),
          if (room.phase == GamePhase.gameOver)
            FilledButton(
              onPressed: () => bloc.endMatch(),
              child: const Text('End match (mock)'),
            ),
          const SizedBox(height: 4),
          const Text('Mock mode: tap "Tick game state" in the app bar to advance phases/pings.',
              style: TextStyle(fontSize: 11)),
        ],
      ),
    );
  }
}

class _CatchCodeChip extends StatelessWidget {
  const _CatchCodeChip({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.key),
          const SizedBox(width: 8),
          Text(
            'Catch Code: $code',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  letterSpacing: 2,
                  fontWeight: FontWeight.bold,
                ),
          ),
        ],
      ),
    );
  }
}

class _CatchPanel extends StatelessWidget {
  const _CatchPanel({
    required this.room,
    required this.bloc,
    required this.seekerId,
  });

  final GameRoom room;
  final GameBloc bloc;
  final String seekerId;

  @override
  Widget build(BuildContext context) {
    final hiders = room.activeHiders;
    if (hiders.isEmpty) {
      return const Text('All hiders caught — seekers win!');
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Catch / Arrest — enter the hider\'s 6-digit code',
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          ...hiders.map((h) => ListTile(
                dense: true,
                title: Text(h.displayName),
                subtitle: Text(
                  h.lastLocation == null
                      ? 'No location yet'
                      : 'Last seen ${_age(h.lastLocationUpdate!)} ago',
                ),
                trailing: TextButton(
                  onPressed: () => _showCatchDialog(context, h),
                  child: const Text('Catch'),
                ),
              )),
        ],
      ),
    );
  }

  String _age(DateTime t) {
    final s = DateTime.now().difference(t).inSeconds;
    return s < 60 ? '$s s' : '${(s / 60).floor()} min';
  }

  Future<void> _showCatchDialog(BuildContext context, Player hider) async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Catch ${hider.displayName}?'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          maxLength: AppConstants.catchCodeLength,
          decoration: const InputDecoration(
            labelText: 'Hider\'s 6-digit Catch Code',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirm tag'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (ok != true || !context.mounted) return;
    final success = bloc.submitCatch(
      seekerId: seekerId,
      hiderId: hider.id,
      code: controller.text.trim(),
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success ? '${hider.displayName} caught!' : 'Invalid code',
        ),
      ),
    );
  }
}