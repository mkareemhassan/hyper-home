import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'data.dart';
import 'map_config.dart';
import 'remote.dart';
import 'state.dart';
import 'store.dart';
import 'widgets.dart';

// ============================ اطلب تاني ============================
class ReorderCard extends StatelessWidget {
  const ReorderCard({super.key});

  @override
  Widget build(BuildContext context) {
    final o = app.orders.isEmpty ? null : app.orders.first;
    if (o == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: C.line),
      ),
      child: Row(children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.replay, color: C.blue, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('اطلب تاني', style: ts(13, FontWeight.w900, C.ink)),
            const SizedBox(height: 2),
            Text('آخر سلة: ${o.count} منتجات · ${o.total} ج.م', style: ts(10, FontWeight.w500, C.grey)),
          ]),
        ),
        GestureDetector(
          onTap: () {
            app.reorder(o);
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text('رجّعنا آخر سلة للسلة بتاعتك', style: ts(12, FontWeight.w700, Colors.white)),
              behavior: SnackBarBehavior.floating,
              backgroundColor: C.ink,
              duration: const Duration(seconds: 2),
            ));
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(color: C.blue, borderRadius: BorderRadius.circular(10)),
            child: Text('أضف للسلة', style: ts(11, FontWeight.w800, Colors.white)),
          ),
        ),
      ]),
    );
  }
}

// ============================ كوبون الخصم ============================
class CouponBox extends StatefulWidget {
  const CouponBox({super.key});
  @override
  State<CouponBox> createState() => _CouponBoxState();
}

class _CouponBoxState extends State<CouponBox> {
  final c = TextEditingController();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: app,
      builder: (context, _) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.line),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.local_offer_outlined, size: 18, color: C.blue),
            const SizedBox(width: 6),
            Text('كوبون خصم', style: ts(13, FontWeight.w800, C.ink)),
            const Spacer(),
            if (app.discount > 0)
              GestureDetector(
                onTap: () => app.clearCoupon(),
                child: Text('شيل الكوبون', style: ts(10, FontWeight.w700, C.red)),
              ),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Field(hint: 'اكتب كود الخصم', controller: c)),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: app.couponBusy ? null : () => app.applyCouponServer(c.text),
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(color: C.blue, borderRadius: BorderRadius.circular(12)),
                child: Center(child: Text('تطبيق', style: ts(12, FontWeight.w800, Colors.white))),
              ),
            ),
          ]),
          if (app.discount > 0) ...[
            const SizedBox(height: 8),
            Text('تم تطبيق ${app.coupon} — وفرت ${app.discount} ج.م',
                style: ts(10, FontWeight.w700, const Color(0xFF1E9E5A))),
          ] else if (app.couponError != null) ...[
            const SizedBox(height: 8),
            Text(app.couponError!, style: ts(10, FontWeight.w700, C.red)),
          ],
        ]),
      ),
    );
  }
}

// ============================ الكوبونات والنقاط ============================
class CouponsScreen extends StatelessWidget {
  const CouponsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: app,
      builder: (context, _) => Scaffold(
        body: Column(children: [
          const TopBar('الكوبونات والنقاط'),
          Expanded(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [C.blue, C.blue2]),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(children: [
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('نقاطك', style: ts(11, FontWeight.w600, Colors.white70)),
                    const SizedBox(height: 2),
                    Text('${app.points} نقطة', style: ts(22, FontWeight.w900, Colors.white)),
                    const SizedBox(height: 2),
                    Text('كل ١٠٠ نقطة = ٥٠ ج.م خصم', style: ts(9, FontWeight.w600, Colors.white70)),
                  ]),
                  const Spacer(),
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(color: C.yellow, borderRadius: BorderRadius.circular(16)),
                    child: const Icon(Icons.stars, color: C.ink, size: 28),
                  ),
                ]),
              ),
              const SizedBox(height: 16),
              Text('كوبونات متاحة', style: ts(14, FontWeight.w800, C.ink)),
              const SizedBox(height: 8),
              ...coupons.map((c) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: C.line),
                    ),
                    child: Row(children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(12)),
                        child: const Icon(Icons.confirmation_number_outlined, size: 20, color: C.blue),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(c.title, style: ts(13, FontWeight.w800, C.ink)),
                          const SizedBox(height: 2),
                          Text(c.desc, style: ts(10, FontWeight.w500, C.grey)),
                        ]),
                      ),
                      GestureDetector(
                        onTap: () {
                          app.applyCouponServer(c.code);
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text('تم تطبيق ${c.code} على السلة', style: ts(12, FontWeight.w700, Colors.white)),
                            behavior: SnackBarBehavior.floating,
                            backgroundColor: C.ink,
                          ));
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(10)),
                          child: Text('استخدم', style: ts(11, FontWeight.w800, C.blue)),
                        ),
                      ),
                    ]),
                  )),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ============================ طلب أسبوعي ============================
class WeeklyScreen extends StatefulWidget {
  const WeeklyScreen({super.key});
  @override
  State<WeeklyScreen> createState() => _WeeklyScreenState();
}

class _WeeklyScreenState extends State<WeeklyScreen> {
  WeeklyPlan? plan;
  static const days = ['السبت', 'الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة'];

  @override
  void initState() {
    super.initState();
    weeklyApi.load().then((p) {
      if (mounted) setState(() => plan = p);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = plan;
    return Scaffold(
      body: Column(children: [
        const TopBar('طلبات أسبوعية'),
        Expanded(
          child: p == null
              ? const Center(child: CircularProgressIndicator(color: C.blue))
              : ListView(padding: const EdgeInsets.all(16), children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [C.navy, C.blue2]),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('سلة الأساسيات كل أسبوع', style: ts(15, FontWeight.w900, Colors.white)),
                          const SizedBox(height: 4),
                          Text('اختار الأصناف واليوم، وإحنا نجهزها لك تلقائي.',
                              style: ts(10, FontWeight.w600, Colors.white70, h: 1.6)),
                        ]),
                      ),
                      Switch(
                        value: p.active,
                        activeColor: C.yellow,
                        onChanged: (v) => setState(() => plan = p.copyWith(active: v)),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  Text('يوم التوصيل', style: ts(13, FontWeight.w800, C.ink)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: List.generate(days.length, (i) {
                      final on = p.weekday == i;
                      return GestureDetector(
                        onTap: () => setState(() => plan = p.copyWith(weekday: i)),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: on ? C.blue : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: on ? C.blue : C.line),
                          ),
                          child: Text(days[i], style: ts(11, FontWeight.w700, on ? Colors.white : C.ink)),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 16),
                  Text('أصناف السلة', style: ts(13, FontWeight.w800, C.ink)),
                  const SizedBox(height: 8),
                  ...products.where((x) => x.stock).map((x) {
                    final on = p.items.contains(x.id);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: on ? C.blue : C.line),
                      ),
                      child: Row(children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: PImg(x.img, width: 42, height: 42, fit: BoxFit.cover),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(x.name, style: ts(12, FontWeight.w800, C.ink)),
                            Text('${money(x.price)} / ${x.unit}', style: ts(10, FontWeight.w500, C.grey)),
                          ]),
                        ),
                        Switch(
                          value: on,
                          onChanged: (v) {
                            final s = {...p.items};
                            if (v) {
                              s.add(x.id);
                            } else {
                              s.remove(x.id);
                            }
                            setState(() => plan = p.copyWith(items: s));
                          },
                        ),
                      ]),
                    );
                  }),
                  const SizedBox(height: 8),
                  PrimaryBtn('حفظ الطلب الأسبوعي', icon: Icons.event_available, onTap: () async {
                    await weeklyApi.save(p);
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('تم الحفظ — طلبك هيوصلك يوم ${days[p.weekday]}', style: ts(12, FontWeight.w700, Colors.white)),
                      behavior: SnackBarBehavior.floating,
                      backgroundColor: C.ink,
                    ));
                  }),
                  const SizedBox(height: 10),
                  Text('النسخة التجريبية: الحفظ على الجهاز. لما يبقى فيه سيرفر هيتحول لجدولة حقيقية.',
                      textAlign: TextAlign.center, style: ts(9, FontWeight.w500, C.grey)),
                ]),
        ),
      ]),
    );
  }
}

// ============================ تتبع الطلب ============================
class OrderTrackingScreen extends StatefulWidget {
  final Order order;
  const OrderTrackingScreen(this.order, {super.key});
  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  late Future<TrackingInfo> f;

  /// تحديث تلقائي كل ١٥ ثانية: العميل بيسيب الشاشة مفتوحة والطلب بيتحرك.
  Timer? _poll;
  bool _polling = false;
  bool _delivered = false;

  /// آخر موقع للمندوب على الخريطة (بيجي من السيرفر لما المندوب يبقى في الطريق).
  Map<String, dynamic>? _pos;
  final MapController _mapCtl = MapController();

  Future<TrackingInfo> _load() =>
      trackingApi.track(widget.order.no, widget.order.placedAt, _delivered);

  Future<void> _refresh() async {
    if (_polling) return;
    _polling = true;
    try {
      final t = await _load();
      if (!mounted) return;
      if (t.delivered) {
        _delivered = true;
        _poll?.cancel();
      }
      setState(() => f = Future.value(t));
    } catch (_) {
      // الشبكة قطعت: نسيب آخر حالة معروضة ونحاول تاني في الدورة الجاية
    } finally {
      _polling = false;
    }
  }

  /// موقع المندوب الحي: بيتقرأ بنفس دورة التحديث (١٥ ثانية).
  Future<void> _loadPos() async {
    if (_delivered) return;
    final p = await remote.livePosition(widget.order.no);
    if (!mounted) return;
    if (p == null) {
      if (_pos != null) setState(() => _pos = null);
      return;
    }
    setState(() => _pos = p);
    // الخريطة بتتحرك مع المندوب لو اتحرك
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        _mapCtl.move(LatLng((p['lat'] as num).toDouble(), (p['lng'] as num).toDouble()), _mapCtl.camera.zoom);
      } catch (_) {}
    });
  }

  @override
  void initState() {
    super.initState();
    _delivered = widget.order.status == 'تم التوصيل';
    f = _load();
    _loadPos();
    _poll = Timer.periodic(const Duration(seconds: 15), (_) {
      if (_delivered) return;
      _refresh();
      _loadPos();
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  static String _telDigits(String s) => s.replaceAll(RegExp(r'[^0-9+]'), '');

  /// رقم المندوب → رابط واتساب دولي (مصر 20).
  static String _waUrl(String s) {
    var d = s.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.startsWith('00')) d = d.substring(2);
    if (d.startsWith('0')) d = '20${d.substring(1)}';
    if (d.length == 10) d = '20$d';
    return 'https://wa.me/$d';
  }

  Future<void> _openUrl(String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Widget _contactBtn(String label, IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 42,
        decoration: BoxDecoration(
          color: color.withOpacity(0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.25)),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(label, style: ts(12, FontWeight.w800, color)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        const TopBar('تتبع الطلب'),
        Expanded(
          child: FutureBuilder<TrackingInfo>(
            future: f,
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator(color: C.blue));
              }
              final t = snap.data!;
              return ListView(padding: const EdgeInsets.all(16), children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [C.blue, C.blue2]),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(children: [
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t.delivered ? 'تم التوصيل' : 'الوصول المتوقع', style: ts(11, FontWeight.w600, Colors.white70)),
                      const SizedBox(height: 2),
                      Text(t.delivered ? 'شكراً ليك' : '${t.etaMinutes} دقيقة',
                          style: ts(24, FontWeight.w900, Colors.white)),
                      const SizedBox(height: 2),
                      Text('طلب \u2066#${widget.order.no}\u2069 · ${t.status}',
                          style: ts(10, FontWeight.w600, Colors.white70)),
                    ]),
                    const Spacer(),
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(color: C.yellow, borderRadius: BorderRadius.circular(16)),
                      child: Icon(t.delivered ? Icons.check : Icons.delivery_dining, color: C.ink, size: 28),
                    ),
                  ]),
                ),
                const SizedBox(height: 14),
                if (_pos != null) _liveMap(_pos!) else _mapBox(),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: C.line),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('حالة الطلب', style: ts(14, FontWeight.w800, C.ink)),
                    const SizedBox(height: 12),
                    ...List.generate(t.steps.length, (i) => _stepRow(t.steps[i], i == t.steps.length - 1)),
                  ]),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: C.line),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(color: C.soft, shape: BoxShape.circle),
                        child: const Icon(Icons.person, color: C.blue, size: 24),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t.driver, style: ts(13, FontWeight.w800, C.ink)),
                          const SizedBox(height: 2),
                          Text(t.driverPhone.isEmpty ? t.vehicle : '${t.driverPhone} · ${t.vehicle}',
                              style: ts(10, FontWeight.w500, C.grey), textDirection: TextDirection.rtl),
                        ]),
                      ),
                    ]),
                    if (t.driverPhone.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                          child: _contactBtn('اتصال', Icons.call, C.blue,
                              () => _openUrl('tel:${_telDigits(t.driverPhone)}')),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _contactBtn('واتساب', Icons.chat_bubble_outline, C.green,
                              () => _openUrl(_waUrl(t.driverPhone))),
                        ),
                      ]),
                    ],
                  ]),
                ),
              ]);
            },
          ),
        ),
      ]),
    );
  }

  /// خريطة حقيقية (OpenStreetMap) بموقع المندوب آخر مرة شارك فيها.
  Widget _liveMap(Map<String, dynamic> p) {
    final lat = (p['lat'] as num).toDouble();
    final lng = (p['lng'] as num).toDouble();
    final acc = (p['accuracy'] as num?)?.toDouble();
    final at = DateTime.tryParse('${p['updated_at']}')?.toLocal();
    final h = at == null
        ? ''
        : '${at.hour % 12 == 0 ? 12 : at.hour % 12}:${at.minute.toString().padLeft(2, '0')} ${at.hour < 12 ? 'ص' : 'م'}';
    return Container(
      height: 200,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: C.line),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(children: [
          FlutterMap(
            mapController: _mapCtl,
            options: MapOptions(
              initialCenter: LatLng(lat, lng),
              initialZoom: 16,
              minZoom: MapConfig.minZoom,
              maxZoom: MapConfig.maxZoom,
              interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
            ),
            children: [
              TileLayer(
                urlTemplate: MapConfig.tileUrlTemplate,
                userAgentPackageName: MapConfig.userAgent,
                maxNativeZoom: MapConfig.maxZoom.toInt(),
              ),
              MarkerLayer(markers: [
                Marker(
                  point: LatLng(lat, lng),
                  width: 46,
                  height: 46,
                  child: Container(
                    decoration: BoxDecoration(
                      color: C.blue,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                    child: const Icon(Icons.delivery_dining, size: 22, color: Colors.white),
                  ),
                ),
              ]),
            ],
          ),
          Positioned(
            top: 8,
            right: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.94), borderRadius: BorderRadius.circular(8)),
              child: Text(
                h.isEmpty ? 'موقع المندوب دلوقتي' : 'موقع المندوب $h',
                style: ts(9, FontWeight.w700, C.ink),
              ),
            ),
          ),
          if (acc != null)
            Positioned(
              bottom: 26,
              right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.9), borderRadius: BorderRadius.circular(6)),
                child: Text('دقة ${acc.round()} متر', style: ts(8, FontWeight.w600, C.grey)),
              ),
            ),
          Positioned(
            bottom: 0,
            left: 0,
            child: GestureDetector(
              onTap: () => launchUrl(Uri.parse(MapConfig.attributionUrl), mode: LaunchMode.externalApplication),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                color: Colors.white.withOpacity(0.85),
                child: Text(MapConfig.attributionText, style: ts(8, FontWeight.w500, C.grey)),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _mapBox() {
    return Container(
      height: 170,
      decoration: BoxDecoration(
        color: const Color(0xFFEDF3EC),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: C.line),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(children: [
          Positioned(top: 52, left: 0, right: 0, child: Container(height: 12, color: Colors.white)),
          Positioned(left: 110, top: 0, bottom: 0, child: Container(width: 12, color: Colors.white)),
          Positioned(top: 30, right: 26, child: Container(
            padding: const EdgeInsets.all(5),
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: const Icon(Icons.storefront, size: 16, color: C.blue),
          )),
          Positioned(bottom: 26, left: 30, child: Container(
            padding: const EdgeInsets.all(5),
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: const Icon(Icons.home, size: 16, color: C.red),
          )),
          Center(
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: C.blue.withOpacity(0.16), shape: BoxShape.circle),
              child: const Icon(Icons.delivery_dining, size: 20, color: C.blue),
            ),
          ),
          Positioned(
            left: 8,
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.9), borderRadius: BorderRadius.circular(6)),
              child: Text('خريطة تقريبية', style: ts(8, FontWeight.w700, C.grey)),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _stepRow(TrackStep s, bool last) {
    final color = s.done ? C.blue : C.line;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Column(children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: s.done ? C.blue : Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: s.done ? C.blue : C.line, width: 2),
            ),
            child: s.done ? const Icon(Icons.check, size: 12, color: Colors.white) : null,
          ),
          if (!last) Expanded(child: Container(width: 2, color: color)),
        ]),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(s.title,
                    style: ts(12, FontWeight.w800, s.done ? C.ink : C.grey)),
                const Spacer(),
                if (s.time.isNotEmpty) Text(s.time, style: ts(9, FontWeight.w600, C.grey)),
              ]),
              const SizedBox(height: 2),
              Text(s.note, style: ts(10, FontWeight.w500, C.grey)),
            ]),
          ),
        ),
      ]),
    );
  }
}
