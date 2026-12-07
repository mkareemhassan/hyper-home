import 'package:flutter/material.dart';
import 'data.dart';

/// مزود الخرائط.
/// النسخة التجريبية بترسم خريطة محاكاة (من غير أي API key).
/// لما يبقى فيه مزود حقيقي (Google Maps / Mapbox / OSM): اعمل كلاس جديد
/// بيطبق MapProvider ويرجّع ودجت الخريطة بتاعه من buildPicker بنفس التوقيع،
/// وغيّر السطر `MapProvider mapProvider = ...` اللي تحت وبس.
abstract class MapProvider {
  GeoPoint get defaultPoint;
  Widget buildPicker({
    required GeoPoint point,
    required ValueChanged<GeoPoint> onChanged,
    required bool confirmed,
  });
}

class SimulatedMapProvider implements MapProvider {
  const SimulatedMapProvider();

  @override
  GeoPoint get defaultPoint => const GeoPoint(29.0661, 31.0995); // بني سويف

  @override
  Widget buildPicker({
    required GeoPoint point,
    required ValueChanged<GeoPoint> onChanged,
    required bool confirmed,
  }) {
    return _SimulatedMap(point: point, onChanged: onChanged, confirmed: confirmed);
  }
}

MapProvider mapProvider = const SimulatedMapProvider();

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

class _SimulatedMap extends StatefulWidget {
  final GeoPoint point;
  final ValueChanged<GeoPoint> onChanged;
  final bool confirmed;
  const _SimulatedMap({required this.point, required this.onChanged, required this.confirmed});

  @override
  State<_SimulatedMap> createState() => _SimulatedMapState();
}

class _SimulatedMapState extends State<_SimulatedMap> {
  late Offset drag;

  @override
  void initState() {
    super.initState();
    final d = mapProvider.defaultPoint;
    drag = Offset((widget.point.lng - d.lng) / 0.00008, -(widget.point.lat - d.lat) / 0.00008);
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 180,
          child: Stack(children: [
            GestureDetector(
              onPanUpdate: (d) {
                setState(() => drag += d.delta);
                final p = mapProvider.defaultPoint;
                widget.onChanged(GeoPoint(
                  p.lat - drag.dy * 0.00008,
                  p.lng + drag.dx * 0.00008,
                ));
              },
              child: Transform.translate(
                offset: drag,
                child: SizedBox(
                  width: 1200,
                  height: 900,
                  child: CustomPaint(painter: _MapPainter()),
                ),
              ),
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
          child: Text('إحداثيات الموقع: ${widget.point.label}', style: ts(10, FontWeight.w600, C.grey)),
        ),
      ]),
    ]);
  }
}

class _MapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFEFF3EC));
    final block = Paint()..color = const Color(0xFFDDEBD8);
    for (var i = 0; i < 16; i++) {
      for (var j = 0; j < 12; j++) {
        if ((i + j) % 4 == 0) continue;
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(i * 78.0 + 6, j * 72.0 + 6, 56, 48), const Radius.circular(6)),
          block,
        );
      }
    }
    final road = Paint()
      ..color = Colors.white
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round;
    for (var y = 130.0; y < size.height; y += 210) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), road);
    }
    for (var x = 150.0; x < size.width; x += 260) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), road);
    }
    final thin = Paint()
      ..color = const Color(0xFFF7F7F2)
      ..strokeWidth = 7;
    for (var y = 40.0; y < size.height; y += 105) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), thin);
    }
    final water = Paint()..color = const Color(0xFFCFE3F5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(size.width * 0.55, 20, 240, 70), const Radius.circular(10)),
      water,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
