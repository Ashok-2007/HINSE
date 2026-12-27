import 'package:material_ui/material_ui.dart';

import 'package:hinse/src/core/constants/app_constants.dart';
import 'package:hinse/src/core/theme/app_theme.dart';
import 'package:hinse/src/core/utils/code_generator.dart';
import 'package:hinse/src/features/lobby/domain/models/game_settings.dart';
import 'package:hinse/src/features/game/bloc/game_bloc.dart';
import 'package:provider/provider.dart';
import 'package:hinse/src/features/host/screens/host_setup_screen.dart';
import 'package:hinse/src/features/lobby/domain/models/game_state.dart';
import 'package:hinse/src/features/lobby/screens/lobby_screen.dart';
import 'package:hinse/src/services/location_service.dart';

/// Root widget. Provides the [GameBloc] and [LocationService] via
/// [MultiProvider] and shows the Home/Join page.
class HinseApp extends StatefulWidget {
  const HinseApp({super.key});

  @override
  State<HinseApp> createState() => _HinseAppState();
}

class _HinseAppState extends State<HinseApp> {
  final LocationService _locationService = LocationService.instance;
  late final GameBloc _gameBloc;

  @override
  void initState() {
    super.initState();
    _gameBloc = GameBloc();
    // Start GPS once so the live screen can stream real fixes; the location
    // service forwards fixes into the room. Mock mode overlays simulated
    // positions for offline testing.
    _locationService.start();
  }

  @override
  void dispose() {
    _gameBloc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<LocationService>.value(value: _locationService),
        ChangeNotifierProvider<GameBloc>.value(value: _gameBloc),
      ],
      child: MaterialApp(
        title: 'HINSE',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: const HomePage(),
      ),
    );
  }
}

/// Convenience accessor to read the [GameBloc] from any widget below the tree.
GameBloc gameBlocOf(BuildContext context) => context.read<GameBloc>();

/// Home & Lobby screen: display name, Create Game (room code + QR), or Join
/// by code. No login required.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _nameController = TextEditingController();
  final _codeController = TextEditingController();
  String _displayName = '';
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _createGame() async {
    final name = _displayName.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter a display name');
      return;
    }
    final consented = await _askConsent();
    if (consented != true || !mounted) return;

    final bloc = context.read<GameBloc>();
    final hostId = 'host_${DateTime.now().millisecondsSinceEpoch}';
    const settings = GameSettings(
      playZoneCenterLatitude: 37.7749,
      playZoneCenterLongitude: -122.4194,
      playZoneRadiusMeters: 300,
      headStartSeconds: 60,
      matchDurationSeconds: 900,
      pingIntervalMinutes: 2,
      numSeekers: 1,
      numHiders: 4,
    );
    bloc.startMatch(hostId: hostId, hostName: name, settings: settings);
    final room = bloc.room!;
    final host = room.players.firstWhere((p) => p.id == hostId);
    final coded = host.copyWith(catchCode: CodeGenerator.generateCatchCode());
    bloc.publishLocation(
      hostId,
      coded.latitude ?? settings.playZoneCenterLatitude,
      coded.longitude ?? settings.playZoneCenterLongitude,
    );
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => HostSetupScreen(
          roomId: room.id,
          hostId: hostId,
          hostName: name,
          settings: settings,
        ),
      ),
    );
  }

  Future<void> _joinGame() async {
    final name = _displayName.trim();
    final code = _codeController.text.trim().toUpperCase();
    if (name.isEmpty) {
      setState(() => _error = 'Enter a display name');
      return;
    }
    if (code.length != AppConstants.roomCodeLength) {
      setState(() => _error =
          'Enter a valid ${AppConstants.roomCodeLength}-character code');
      return;
    }
    final consented = await _askConsent();
    if (consented != true || !mounted) return;

    final bloc = context.read<GameBloc>();
    final playerId = 'p_${DateTime.now().millisecondsSinceEpoch}';
    // Mock: the single in-memory room is the joined room. A real backend
    // would look up [code] before joining.
    bloc.join(
      playerId: playerId,
      displayName: name,
      role: PlayerRole.hider,
    );
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => LobbyScreen(
          roomId: code,
          playerId: playerId,
          displayName: name,
          isHost: false,
        ),
      ),
    );
  }

  Future<bool?> _askConsent() {
    return showDialog<bool>(
      context: context,
      builder: (_) => const SafetyConsentDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.people_alt, size: 64),
                  const SizedBox(height: 8),
                  Text(
                    'HINSE',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(
                          fontWeight: FontWeight.bold,
                          letterSpacing: 2,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Hide & Seek, real-time, anywhere.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Display name',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => _displayName = v,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _createGame,
                    child: const Text('Create Game'),
                  ),
                  const SizedBox(height: 12),
                  const Row(
                    children: [
                      Expanded(child: Divider()),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text('or join with code'),
                      ),
                      Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _codeController,
                    maxLength: AppConstants.roomCodeLength,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Room code',
                      border: OutlineInputBorder(),
                      counterText: '',
                    ),
                    onChanged: (v) => _codeController.text = v.toUpperCase(),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _joinGame,
                    child: const Text('Join Game'),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  const _PrivacyNotice(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One-time safety consent shown before joining a match.
class SafetyConsentDialog extends StatelessWidget {
  const SafetyConsentDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Safety check'),
      content: const Text(
        'Before you join:\n'
        '• Stay off roads and away from traffic.\n'
        '• Respect private property and local laws.\n'
        '• No rough play — tags must be soft.\n'
        '• Anyone can call a safe word to stop instantly.\n\n'
        'Your live location is shared only with the active match and is '
        'deleted automatically when the match ends.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('I understand'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

class _PrivacyNotice extends StatelessWidget {
  const _PrivacyNotice();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Privacy & safety',
            style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 4),
        const Text(
          'No login required. Room codes are 6 characters. '
          'Live GPS is used only during an active match and is cleared when '
          'the match ends.',
          style: TextStyle(fontSize: 12),
        ),
      ],
    );
  }
}