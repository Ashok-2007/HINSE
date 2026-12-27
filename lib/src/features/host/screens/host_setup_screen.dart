import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:hinse/src/features/game/bloc/game_bloc.dart';

import 'package:hinse/src/features/game/screens/live_game_screen.dart';
import 'package:hinse/src/features/host/widgets/zone_picker_map.dart';
import 'package:hinse/src/features/lobby/domain/models/game_settings.dart';

/// Host rule setup: play zone (interactive map circle), timers, ping interval,
/// team counts, shrinking zone / storm, and infection mode.
class HostSetupScreen extends StatefulWidget {
  const HostSetupScreen({
    super.key,
    required this.roomId,
    required this.hostId,
    required this.hostName,
    required this.settings,
  });

  final String roomId;
  final String hostId;
  final String hostName;
  final GameSettings settings;

  @override
  State<HostSetupScreen> createState() => _HostSetupScreenState();
}

class _HostSetupScreenState extends State<HostSetupScreen> {
  late GameSettings _settings = widget.settings;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Host rules — ${widget.hostName}')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _SectionTitle('Play zone'),
                    ZonePickerMap(
                      center: _settings.playZoneCenter,
                      radiusMeters: _settings.playZoneRadiusMeters,
                      onCenterChanged: (c) => setState(() {
                        _settings = _settings.copyWith(
                          playZoneCenterLatitude: c.latitude,
                          playZoneCenterLongitude: c.longitude,
                        );
                      }),
                      onRadiusChanged: (r) => setState(() {
                        _settings = _settings.copyWith(
                          playZoneRadiusMeters: r,
                        );
                      }),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Text('Radius (m):'),
                        Expanded(
                          child: Slider(
                            min: 50,
                            max: 5000,
                            divisions: 99,
                            value: _settings.playZoneRadiusMeters,
                            onChanged: (v) => setState(() {
                              _settings = _settings.copyWith(
                                playZoneRadiusMeters: v,
                              );
                            }),
                          ),
                        ),
                        Text('${_settings.playZoneRadiusMeters.round()}'),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SwitchListTile(
                      title: const Text('Shrinking zone / storm'),
                      subtitle: const Text(
                        'Late-game: the zone shrinks to a target radius.',
                      ),
                      value: _settings.shrinkingZoneEnabled,
                      onChanged: (v) => setState(() {
                        _settings = _settings.copyWith(
                          shrinkingZoneEnabled: v,
                          shrinkTargetRadiusMeters:
                              v ? _settings.playZoneRadiusMeters * 0.4 : null,
                          shrinkDurationSeconds:
                              v ? _settings.matchDurationSeconds ~/ 2 : null,
                        );
                      }),
                    ),
                    if (_settings.shrinkingZoneEnabled)
                      ListTile(
                        dense: true,
                        title: const Text('Shrink target radius (m)'),
                        subtitle: Text(
                          '${_settings.shrinkTargetRadiusMeters?.round() ?? 0} '
                          'over ${(_settings.shrinkDurationSeconds ?? 0) ~/ 60} min',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() {
                            _settings = _settings.copyWith(
                              shrinkingZoneEnabled: false,
                              shrinkTargetRadiusMeters: null,
                              shrinkDurationSeconds: null,
                            );
                          }),
                        ),
                      ),
                    const _SectionTitle('Timers'),
                    _NumberPicker(
                      label: 'Head start (seconds)',
                      value: _settings.headStartSeconds,
                      min: 10,
                      max: 600,
                      onChanged: (v) => setState(() {
                        _settings = _settings.copyWith(headStartSeconds: v);
                      }),
                    ),
                    _NumberPicker(
                      label: 'Match duration (seconds)',
                      value: _settings.matchDurationSeconds,
                      min: 60,
                      max: 1800,
                      onChanged: (v) => setState(() {
                        _settings = _settings.copyWith(matchDurationSeconds: v);
                      }),
                    ),
                    const _SectionTitle('Pings & teams'),
                    DropdownButtonFormField<int>(
                      decoration: const InputDecoration(labelText: 'Ping interval'),
                      initialValue: _settings.pingIntervalMinutes,
                      items: const [
                        DropdownMenuItem(value: 1, child: Text('1 minute')),
                        DropdownMenuItem(value: 2, child: Text('2 minutes')),
                        DropdownMenuItem(value: 5, child: Text('5 minutes')),
                      ],
                      onChanged: (v) => setState(() {
                        if (v != null) {
                          _settings = _settings.copyWith(
                            pingIntervalMinutes: v,
                          );
                        }
                      }),
                    ),
                    _NumberPicker(
                      label: 'Seekers',
                      value: _settings.numSeekers,
                      min: 1,
                      max: 10,
                      onChanged: (v) => setState(() {
                        _settings = _settings.copyWith(numSeekers: v);
                      }),
                    ),
                    _NumberPicker(
                      label: 'Hiders',
                      value: _settings.numHiders,
                      min: 1,
                      max: 10,
                      onChanged: (v) => setState(() {
                        _settings = _settings.copyWith(numHiders: v);
                      }),
                    ),
                    SwitchListTile(
                      title: const Text('Infection mode'),
                      subtitle: const Text(
                        'Caught hiders become seekers.',
                      ),
                      value: _settings.infectionModeEnabled,
                      onChanged: (v) => setState(() {
                        _settings = _settings.copyWith(
                          infectionModeEnabled: v,
                        );
                      }),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: () {
                        final bloc = context.read<GameBloc>();
                        bloc.updateSettings(_settings);
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) => LiveGameScreen(roomId: widget.roomId),
                          ),
                        );
                      },
                      child: const Text('Open live map'),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Mock mode: the in-memory room starts in LOBBY. '
                      'From the lobby press "Start match (mock)" then the map '
                      'is released after 2 s, or tick the game state to advance.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 16),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }
}

class _NumberPicker extends StatelessWidget {
  const _NumberPicker({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label)),
        IconButton(
          icon: const Icon(Icons.remove_circle_outline),
          onPressed: value > min ? () => onChanged(value - 1) : null,
        ),
        Text('$value', style: const TextStyle(fontWeight: FontWeight.bold)),
        IconButton(
          icon: const Icon(Icons.add_circle_outline),
          onPressed: value < max ? () => onChanged(value + 1) : null,
        ),
      ],
    );
  }
}