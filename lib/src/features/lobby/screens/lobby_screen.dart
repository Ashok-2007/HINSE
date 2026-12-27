import 'package:material_ui/material_ui.dart';

import 'package:hinse/src/features/lobby/domain/models/game_state.dart';
import 'package:hinse/src/features/game/bloc/game_bloc.dart';
import 'package:provider/provider.dart';
import 'package:hinse/src/features/game/screens/live_game_screen.dart';

/// Lobby shown while players join and before the host starts the match.
class LobbyScreen extends StatelessWidget {
  const LobbyScreen({
    super.key,
    required this.roomId,
    required this.playerId,
    required this.displayName,
    required this.isHost,
  });

  final String roomId;
  final String playerId;
  final String displayName;
  final bool isHost;

  @override
  Widget build(BuildContext context) {
    final bloc = context.watch<GameBloc>();
    final room = bloc.room;
    if (room == null) {
      return const Scaffold(body: Center(child: Text('No room')));
    }
    final me = room.players.where((p) => p.id == playerId).firstOrNull;

    return Scaffold(
      appBar: AppBar(title: Text('Room $roomId')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Lobby — ${room.displayName}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'You: ${me?.displayName ?? displayName} '
              '(${me?.role.name ?? 'unknown'})${me?.isHost == true ? ' · host' : ''}',
            ),
            Text(
              'Phase: ${room.phase.name}\n'
              'Players: ${room.players.length} '
              '(${room.hiders.length} hiders, ${room.seekers.length} seekers)',
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView(
                children: [
                  for (final p in room.players)
                    ListTile(
                      leading: Icon(
                        p.role == PlayerRole.hider
                            ? Icons.visibility_off
                            : Icons.search,
                      ),
                      title: Text(p.displayName),
                      subtitle: Text(
                        '${p.role.name}${p.isHost ? ' · host' : ''}'
                        '${p.isCaught ? ' · caught' : ''}',
                      ),
                    ),
                ],
              ),
            ),
            if (isHost && room.phase == GamePhase.lobby)
              FilledButton(
                onPressed: () {
                  bloc.beginHeadStart();
                  Future.delayed(const Duration(seconds: 2), () {
                    if (bloc.room?.phase == GamePhase.headStart) {
                      bloc.releaseSeekers();
                    }
                  });
                },
                child: const Text('Start match (mock)'),
              ),
            if (room.phase == GamePhase.headStart || room.phase == GamePhase.activeGame)
              FilledButton(
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    builder: (_) => LiveGameScreen(roomId: roomId),
                  ),
                ),
                child: const Text('Open live map'),
              ),
            const SizedBox(height: 8),
            const Text(
              'Host rule setup with interactive map circle: Host Setup Screen.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}