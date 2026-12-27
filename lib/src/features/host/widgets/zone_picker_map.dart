import 'package:material_ui/material_ui.dart';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Interactive map for the host to pick the play-zone center and adjust the
/// radius. Tap the map to move the center; the radius slider adjusts the size.
class ZonePickerMap extends StatefulWidget {
  const ZonePickerMap({
    super.key,
    required this.center,
    required this.radiusMeters,
    required this.onCenterChanged,
    required this.onRadiusChanged,
  });

  final LatLng center;
  final double radiusMeters;
  final ValueChanged<LatLng> onCenterChanged;
  final ValueChanged<double> onRadiusChanged;

  @override
  State<ZonePickerMap> createState() => _ZonePickerMapState();
}

class _ZonePickerMapState extends State<ZonePickerMap> {
  final MapController _mapController = MapController();
  bool _isMapReady = false;

  void _safeMove(LatLng center, double zoom) {
    if (!mounted || !_isMapReady) return;
    _mapController.move(center, zoom);
  }

  @override
  void didUpdateWidget(covariant ZonePickerMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.center != widget.center) {
      final zoom = _isMapReady ? _mapController.camera.zoom : 15.0;
      _safeMove(widget.center, zoom);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 260,
        child: FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: widget.center,
            initialZoom: 15,
            onMapReady: () {
              _isMapReady = true;
            },
            onTap: (tapPosition, point) {
              widget.onCenterChanged(point);
              _safeMove(point, 15);
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.hinse',
            ),
            CircleLayer(
              circles: [
                CircleMarker(
                  point: widget.center,
                  radius: widget.radiusMeters,
                  color: Colors.blue.withValues(alpha: 0.15),
                  borderColor: Colors.blue,
                  borderStrokeWidth: 2,
                ),
              ],
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: widget.center,
                  width: 40,
                  height: 40,
                  child: const Icon(Icons.circle, size: 30, color: Colors.blue),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}