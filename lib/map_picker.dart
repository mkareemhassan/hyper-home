import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'data.dart';
import 'map_config.dart';

/// مزود الخرائط.
/// الخريطة الحقيقية بتيجي من OpenStreetMap (مجاني، من غير مفتاح).
/// لو اتغير المزود: اعمل كلاس جديد بيطبق MapProvider وبدّل السطر اللي تحت.
abstract class MapProvider {
  GeoPoint get defaultPoint;
  Widget buildPicker({
    required GeoPoint point,
    required ValueChanged<GeoPoint> onChanged,
    required bool confirmed,
  });
}

class OsmMapProvider implements MapProvider {
  const OsmMapProvider();

  @override
  GeoPoint get defaultPoint => const GeoPoint(29.0661, 31.0995); // بني سويف

  @override
  Widget buildPicker({
    required GeoPoint point,
    required ValueChanged<GeoPoint> onChanged,
    required bool confirmed,
  }) {
    return _OsmMapPicker(point: point, onChanged: onChanged, confirmed: confirmed);
  }
}

MapProvider mapProvider = const OsmMapProvider();

/// الواجهة اللي شاشة إتمام الطلب بتستخدمها.
class MapPicker extends StatelessWidget {
  final GeoPoint initial;
  final bool confirmed;
  final ValueChanged<GeoPoint> onChanged;
  const MapPicker({super.key, required this.initial, required this.onChanged, this.confirmed = false});

  @override
  Widget build(BuildContext context) => mapProvider.buildPicker(
        point: initial,
        onChanged: onChanged,
        confirmed: confirmed,
      );
}

class _OsmMapPicker extends StatefulWidget {
  final GeoPoint point;
  final ValueChanged<GeoPoint> onChanged;
  final bool confirmed;
  const _OsmMapPicker({required this.point, required this.onChanged, required this.confirmed});

  @override
  State<_OsmMapPicker> createState() => _OsmMapPickerState();
}

class _OsmMapPickerState extends State<_OsmMapPicker> {
  final MapController _map = MapController();

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 180,
          child: Stack(children: [
            FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: LatLng(widget.point.lat, widget.point.lng),
                initialZoom: MapConfig.initialZoom,
                minZoom: MapConfig.minZoom,
                maxZoom: MapConfig.maxZoom,
                onPositionChanged: (camera, hasGesture) {
                  if (!hasGesture) return;
                  widget.onChanged(GeoPoint(camera.center.latitude, camera.center.longitude));
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: MapConfig.tileUrlTemplate,
                  userAgentPackageName: MapConfig.userAgent,
                  maxNativeZoom: MapConfig.maxZoom.toInt(),
                ),
              ],
            ),
            Center(
              child: Transform.translate(
                offset: const Offset(0, -18),
                child: Icon(Icons.location_pin, size: 42, color: widget.confirmed ? C.blue : C.red),
              ),
            ),
            Positioned(
              top: 8,
              left: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.92), borderRadius: BorderRadius.circular(8)),
                child: Text('حرّك الخريطة وحدد موقعك', style: ts(9, FontWeight.w700, C.grey)),
              ),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              child: GestureDetector(
                onTap: () => launchUrl(Uri.parse(MapConfig.attributionUrl), mode: LaunchMode.externalApplication),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  color: Colors.white.withOpacity(0.82),
                  child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(MapConfig.attributionText, style: ts(8, FontWeight.w600, C.grey)),
                ),
                ),
              ),
            ),
            if (widget.confirmed)
              Positioned(
                bottom: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: const Color(0xFF1E9E5A), borderRadius: BorderRadius.circular(8)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.check, size: 12, color: Colors.white),
                    const SizedBox(width: 4),
                    Text('تم تحديد الموقع', style: ts(9, FontWeight.w800, Colors.white)),
                  ]),
                ),
              ),
          ]),
        ),
      ),
      const SizedBox(height: 8),
      Row(children: [
        const Icon(Icons.my_location, size: 15, color: C.blue),
        const SizedBox(width: 6),
        Expanded(
          child: Text('إحداثيات الموقع: \u2066${widget.point.label}\u2069', style: ts(10, FontWeight.w600, C.grey)),
        ),
      ]),
    ]);
  }
}
