import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'data.dart';
import 'numbers.dart';
import 'remote.dart';
import 'wake_lock.dart';
import 'widgets.dart';

const kPreparing = 'قيد التوصيل';
const kOnWay = 'في الطريق إليك';
const kDone = 'تم التوصيل';

/// واجهة المندوب على نفس الموقع: /#/courier
/// الدخول برقم الموبايل + كلمة السر اللي الأدمن بيحددها من لوحة التحكم.
/// الطلبات بتيجي من السيرفر بالتوكن بتاع المندوب، وكل مندوب بيشوف طلباته بس.
class COrder {
  final String no;
  final String customer;
  final String phone;
  final String address;
  final int total;
  final String status;
  COrder({
    required this.no,
    required this.customer,
    required this.phone,
    required this.address,
    required this.total,
    required this.status,
  });
}

String courierStatusLabel(String s) {
  switch (s) {
    case 'delivered':
      return kDone;
    case 'on_the_way':
      return kOnWay;
    case 'cancelled':
      return 'ملغي';
    default:
      return kPreparing;
  }
}

class CourierApp extends StatelessWidget {
  const CourierApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'هايبر هوم - المندوب',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Cairo',
        scaffoldBackgroundColor: C.bg,
        colorScheme: ColorScheme.fromSeed(seedColor: C.blue),
      ),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: const CourierPage(),
    );
  }
}

class CourierPage extends StatefulWidget {
  const CourierPage({super.key, this.embedded = false});
  final bool embedded;

  @override
  State<CourierPage> createState() => _CourierPageState();
}

class _CourierPageState extends State<CourierPage> {
  final userC = TextEditingController();
  final passC = TextEditingController();
  String? token;
  String? name;
  bool busy = false;
  String? err;
  bool serverDown = false;
  List<COrder> list = [];

  // مشاركة الموقع مع العميل
  StreamSubscription<Position>? _posSub;
  String? _shareOrder;
  String? _shareMsg;
  DateTime _lastPush = DateTime.fromMillisecondsSinceEpoch(0);

  String _hms(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:${d.second.toString().padLeft(2, '0')}';

  /// بيبدأ يشارك موقع المندوب على الطلب من لحظة ما يبقى في الطريق.
  Future<void> _startSharing(String orderNo) async {
    await _stopSharing();
    if (!mounted) return;
    if (!kIsWeb) {
      // مشاركة الموقع بقت من صفحة المندوب في المتصفح بس (التطبيق مابيطلبش موقع).
      setState(() => _shareMsg = 'افتح بوابة المندوب من المتصفح عشان تشارك موقعك');
      return;
    }
    setState(() {
      _shareOrder = orderNo;
      _shareMsg = 'بنجهز الموقع...';
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) setState(() => _shareMsg = 'خدمة الموقع مقفولة على الموبايل - افتحها عشان العميل يشوفك');
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        if (mounted) {
          setState(() => _shareMsg = perm == LocationPermission.deniedForever
              ? 'الموقع مرفوض نهائي - فعّله من إعدادات التطبيق'
              : 'من غير إذن الموقع، العميل مش هيشوفك');
        }
        return;
      }
      await wakeLockOn(); // الشاشة مابتقفلش وهو في التوصيل
      if (mounted) setState(() => _shareMsg = 'بتشارك موقعك دلوقتي');
      _posSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 10),
      ).listen((Position p) async {
        final now = DateTime.now();
        if (now.difference(_lastPush).inSeconds < 10) return;
        _lastPush = now;
        final r = await remote.rpc('courier_share_position', {
          'p_token': token,
          'p_order': orderNo,
          'p_lat': p.latitude,
          'p_lng': p.longitude,
          'p_accuracy': p.accuracy,
        });
        if (!mounted) return;
        if (r is Map && r['ok'] == true) {
          wakeLockOn(); // لو المتصفح فك القفل (التاب اختفى ورجع) بنطلبه تاني
          setState(() => _shareMsg = 'موقعك متحدث ${_hms(now)}');
        } else if (r is Map && r['error'] == 'order_closed') {
          await _stopSharing();
        }
      }, onError: (Object e) {
        if (mounted) setState(() => _shareMsg = 'الموقع قطع - حاول تاني');
      });
    } catch (_) {
      if (mounted) setState(() => _shareMsg = 'مش قادر أشغل الموقع على الجهاز ده');
    }
  }

  Future<void> _stopSharing() async {
    await _posSub?.cancel();
    _posSub = null;
    await wakeLockOff();
    if (mounted) {
      setState(() {
        _shareOrder = null;
        _shareMsg = null;
      });
    }
  }

  @override
  void dispose() {
    _posSub?.cancel();
    wakeLockOff();
    userC.dispose();
    passC.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    final u = normalizeDigits(userC.text).trim();
    final p = passC.text;
    if (u.length < 4 || p.length < 4) {
      setState(() => err = 'اكتب رقم الموبايل وكلمة السر');
      return;
    }
    setState(() {
      busy = true;
      err = null;
    });
    final r = await remote.rpc('courier_login', {'p_username': u, 'p_password': p});
    if (!mounted) return;
    if (r is! List || r.isEmpty) {
      setState(() {
        busy = false;
        err = 'الرقم أو كلمة السر غلط';
      });
      return;
    }
    final row = r.first as Map<String, dynamic>;
    setState(() {
      token = (row['token'] ?? '').toString();
      name = (row['courier_name'] ?? '').toString();
      busy = false;
    });
    await _load();
  }

  Future<void> _load() async {
    final t = token;
    if (t == null || t.isEmpty) return;
    final r = await remote.rpc('courier_orders', {'p_token': t});
    if (!mounted) return;
    if (r is! List) {
      setState(() => serverDown = true);
      return;
    }
    setState(() {
      serverDown = false;
      list = r.map((e) {
        final m = e as Map<String, dynamic>;
        return COrder(
          no: (m['order_number'] ?? '').toString(),
          customer: (m['customer_name'] ?? '').toString(),
          phone: (m['customer_phone'] ?? '').toString(),
          address: (m['address'] ?? '').toString(),
          total: ((m['total'] as num?) ?? 0).round(),
          status: (m['status'] ?? '').toString(),
        );
      }).toList();
    });
  }

  Future<void> _set(COrder o, String status) async {
    final ok = await remote.rpc('courier_set_status', {'p_token': token, 'p_order': o.no, 'p_status': status});
    if (ok == true) {
      if (status == 'on_the_way') {
        await _startSharing(o.no);
      } else if (status == 'delivered' || status == 'cancelled') {
        if (_shareOrder == o.no) await _stopSharing();
      }
    }
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok == true ? 'الطلب ${o.no} اتحدث' : 'مش قدرت أحدث الطلب - حاول تاني',
          style: ts(12, FontWeight.w700, Colors.white)),
      behavior: SnackBarBehavior.floating,
      backgroundColor: ok == true ? C.ink : C.red,
    ));
  }

  void _logout() {
    _stopSharing();
    setState(() {
      token = null;
      name = null;
      list = [];
      passC.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final body = token == null ? _login() : _list();
    if (widget.embedded) {
      return Scaffold(
        body: Column(children: [
          TopBar('المندوب', trailing: _logoutBtn()),
          Expanded(child: body),
        ]),
      );
    }
    return Scaffold(body: body);
  }

  Widget? _logoutBtn() {
    if (token == null) return null;
    return IconButton(
      onPressed: _logout,
      icon: const Icon(Icons.logout, color: Colors.white, size: 20),
    );
  }

  Widget _header(String title, String sub) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 22),
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [C.navy, C.blue], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(children: [
          Row(children: [
            const Spacer(),
            if (token != null) _logoutBtn() ?? const SizedBox(width: 40),
          ]),
          const SizedBox(height: 14),
          SizedBox(height: 54, child: Image.asset(Img.logo, fit: BoxFit.contain)),
          const SizedBox(height: 10),
          Text(title, style: ts(17, FontWeight.w900, Colors.white)),
          const SizedBox(height: 3),
          Text(sub, style: ts(10, FontWeight.w600, Colors.white70)),
        ]),
      ),
    );
  }

  Widget _login() {
    return ListView(padding: EdgeInsets.zero, children: [
      _header('بوابة المندوب', 'ادخل برقم الموبايل وكلمة السر'),
      Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('رقم الموبايل', style: ts(12, FontWeight.w800, C.ink)),
          const SizedBox(height: 6),
          Field(hint: '01xxxxxxxxx', controller: userC, type: TextInputType.phone),
          const SizedBox(height: 14),
          Text('كلمة السر', style: ts(12, FontWeight.w800, C.ink)),
          const SizedBox(height: 6),
          Field(hint: '••••••', controller: passC, obscure: true),
          if (err != null) ...[
            const SizedBox(height: 8),
            Text(err!, style: ts(11, FontWeight.w700, C.red)),
          ],
          const SizedBox(height: 16),
          PrimaryBtn(busy ? 'لحظة...' : 'دخول', icon: Icons.login, onTap: busy ? null : _signIn),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              const Icon(Icons.info_outline, size: 16, color: C.blue),
              const SizedBox(width: 8),
              Expanded(
                child: Text('كلمة السر بيحددها الأدمن من لوحة التحكم. كل مندوب بيشوف الطلبات المسندة له بس.',
                    style: ts(10, FontWeight.w600, C.blue, h: 1.6)),
              ),
            ]),
          ),
        ]),
      ),
    ]);
  }

  Widget _list() {
    final active = list.where((o) => o.status != 'delivered' && o.status != 'cancelled').toList();
    final done = list.where((o) => o.status == 'delivered' || o.status == 'cancelled').toList();
    return ListView(padding: EdgeInsets.zero, children: [
      _header('طلباتي', 'المندوب: ${name ?? ''}'),
      if (serverDown)
        Container(
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFFDECEC), borderRadius: BorderRadius.circular(12)),
          child: Text('مش قادر أوصل للسيرفر دلوقتي - دوس تحديث', style: ts(11, FontWeight.w700, C.red)),
        ),
      if (_shareOrder != null)
        Container(
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFE8F0FF), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            const Icon(Icons.my_location, size: 18, color: C.blue),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('مشاركة الموقع على ${_shareOrder}', style: ts(11.5, FontWeight.w800, C.ink)),
                const SizedBox(height: 2),
                Text(_shareMsg ?? '', style: ts(10.5, FontWeight.w600, C.grey)),
              ]),
            ),
            GestureDetector(
              onTap: _stopSharing,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: C.line)),
                child: Text('إيقاف', style: ts(10.5, FontWeight.w800, C.red)),
              ),
            ),
          ]),
        ),
      if (list.isEmpty)
        Padding(
          padding: const EdgeInsets.all(32),
          child: Column(children: [
            const Icon(Icons.inbox_outlined, size: 42, color: C.grey),
            const SizedBox(height: 10),
            Text('مفيش طلبات مسندة ليك دلوقتي', style: ts(13, FontWeight.w700, C.ink)),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: _load,
              child: Text('تحديث', style: ts(12, FontWeight.w800, C.blue)),
            ),
          ]),
        ),
      if (active.isNotEmpty) ...[
        SectionHead('شغال عليها', action: 'تحديث', onTap: _load),
        ...active.map((o) => _card(o)),
      ],
      if (done.isNotEmpty) ...[
        SectionHead('خلصت'),
        ...done.map((o) => _card(o)),
      ],
      const SizedBox(height: 20),
    ]);
  }

  Widget _card(COrder o) {
    final label = courierStatusLabel(o.status);
    final onWay = o.status == 'on_the_way';
    final finished = o.status == 'delivered' || o.status == 'cancelled';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: C.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: finished
                  ? const Color(0xFFE7F8EE)
                  : (onWay ? const Color(0xFFE8F0FF) : const Color(0xFFFFF4D6)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(label,
                style: ts(10, FontWeight.w800,
                    finished ? const Color(0xFF1E9E5A) : (onWay ? C.blue : const Color(0xFFB07A00)))),
          ),
          const Spacer(),
          Text(o.no, style: ts(13, FontWeight.w900, C.ink)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          const Icon(Icons.person_outline, size: 16, color: C.grey),
          const SizedBox(width: 6),
          Expanded(
            child: Text(o.phone.isEmpty ? o.customer : o.phone, style: ts(12, FontWeight.w700, C.ink)),
          ),
          const Icon(Icons.call, size: 15, color: C.blue),
        ]),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.location_on_outlined, size: 16, color: C.grey),
          const SizedBox(width: 6),
          Expanded(
            child: Text(o.address, style: ts(11, FontWeight.w500, C.grey, h: 1.5)),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          const Spacer(),
          Text('الإجمالي ${money(o.total)}', style: ts(11, FontWeight.w800, C.blue)),
        ]),
        if (!finished) ...[
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: GestureDetector(
                onTap: () => _set(o, onWay ? 'delivered' : 'on_the_way'),
                child: Container(
                  height: 42,
                  decoration: BoxDecoration(
                      color: onWay ? const Color(0xFF1E9E5A) : C.blue,
                      borderRadius: BorderRadius.circular(12)),
                  child: Center(
                    child: Text(onWay ? 'تم التوصيل' : 'خرج للتوصيل',
                        style: ts(12, FontWeight.w800, Colors.white)),
                  ),
                ),
              ),
            ),
          ]),
        ],
      ]),
    );
  }
}
