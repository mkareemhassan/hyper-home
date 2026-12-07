import 'package:flutter/material.dart';
import 'data.dart';
import 'state.dart';
import 'widgets.dart';

const kPreparing = 'قيد التوصيل';
const kOnWay = 'في الطريق إليك';
const kDone = 'تم التوصيل';

/// واجهة المندوب. النسخة التجريبية بتقرا الطلبات من نفس المخزن المحلي،
/// ولما يبقى فيه سيرفر: كلاس جديد بيطبق CouriersApi وبس.
abstract class CouriersApi {
  Future<bool> signIn(String phone);
  Future<List<Order>> assigned(String phone);
  Future<void> setStatus(String phone, int no, String status);
}

class LocalCouriersApi implements CouriersApi {
  @override
  Future<bool> signIn(String phone) async => phone.trim().length >= 8;

  @override
  Future<List<Order>> assigned(String phone) async {
    await app.loadOrders();
    return app.orders;
  }

  @override
  Future<void> setStatus(String phone, int no, String status) => app.setOrderStatus(no, status);
}

CouriersApi couriersApi = LocalCouriersApi();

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
  final phoneC = TextEditingController();
  String? phone;
  bool busy = false;
  String? err;
  List<Order> list = [];

  @override
  void dispose() {
    phoneC.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    final p = phoneC.text.trim();
    setState(() {
      busy = true;
      err = null;
    });
    final ok = await couriersApi.signIn(p);
    if (!ok) {
      setState(() {
        busy = false;
        err = 'اكتب رقم موبايل صحيح';
      });
      return;
    }
    final orders = await couriersApi.assigned(p);
    if (!mounted) return;
    setState(() {
      phone = p;
      list = orders;
      busy = false;
    });
  }

  Future<void> _refresh() async {
    if (phone == null) return;
    final orders = await couriersApi.assigned(phone!);
    if (!mounted) return;
    setState(() => list = orders);
  }

  Future<void> _set(Order o, String status) async {
    await couriersApi.setStatus(phone!, o.no, status);
    await _refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('الطلب #${o.no} اتحدث: $status', style: ts(12, FontWeight.w700, Colors.white)),
      behavior: SnackBarBehavior.floating,
      backgroundColor: C.ink,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final body = phone == null ? _login() : _list();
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
    if (phone == null) return null;
    return IconButton(
      onPressed: () => setState(() {
        phone = null;
        list = [];
        phoneC.clear();
      }),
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
            if (phone != null) _logoutBtn() ?? const SizedBox(width: 40),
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
      _header('بوابة المندوب', 'ادخل برقم الموبايل بتاعك'),
      Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('رقم الموبايل', style: ts(12, FontWeight.w800, C.ink)),
          const SizedBox(height: 6),
          Field(hint: '01xxxxxxxxx', controller: phoneC, type: TextInputType.phone),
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
                child: Text('نسخة تجريبية: أي رقم موبايل بيفتح قائمة الطلبات المسندة للمندوب.',
                    style: ts(10, FontWeight.w600, C.blue, h: 1.6)),
              ),
            ]),
          ),
        ]),
      ),
    ]);
  }

  Widget _list() {
    final active = list.where((o) => o.status != kDone).toList();
    final done = list.where((o) => o.status == kDone).toList();
    return ListView(padding: EdgeInsets.zero, children: [
      _header('طلباتي', 'المندوب: $phone'),
      if (list.isEmpty)
        Padding(
          padding: const EdgeInsets.all(32),
          child: Column(children: [
            const Icon(Icons.inbox_outlined, size: 42, color: C.grey),
            const SizedBox(height: 10),
            Text('مفيش طلبات مسندة ليك دلوقتي', style: ts(13, FontWeight.w700, C.ink)),
          ]),
        ),
      if (active.isNotEmpty) ...[
        SectionHead('شغال عليها', action: 'تحديث', onTap: _refresh),
        ...active.map((o) => _card(o)),
      ],
      if (done.isNotEmpty) ...[
        SectionHead('خلصت'),
        ...done.map((o) => _card(o)),
      ],
      const SizedBox(height: 20),
    ]);
  }

  Widget _card(Order o) {
    final onWay = o.status == kOnWay;
    final finished = o.status == kDone;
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
              color: finished ? const Color(0xFFE7F8EE) : (onWay ? const Color(0xFFE8F0FF) : const Color(0xFFFFF4D6)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(o.status,
                style: ts(10, FontWeight.w800,
                    finished ? const Color(0xFF1E9E5A) : (onWay ? C.blue : const Color(0xFFB07A00)))),
          ),
          const Spacer(),
          Text('#${o.no}', style: ts(13, FontWeight.w900, C.ink)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          const Icon(Icons.person_outline, size: 16, color: C.grey),
          const SizedBox(width: 6),
          Expanded(
            child: Text(o.phone.isEmpty ? 'عميل هايبر هوم' : o.phone,
                style: ts(12, FontWeight.w700, C.ink)),
          ),
          const Icon(Icons.call, size: 15, color: C.blue),
        ]),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.location_on_outlined, size: 16, color: C.grey),
          const SizedBox(width: 6),
          Expanded(
            child: Text(app.address, style: ts(11, FontWeight.w500, C.grey, h: 1.5)),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          ...o.lines.take(3).map((l) => Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: PImg(l.p.img, width: 38, height: 38),
                ),
              )),
          const Spacer(),
          Text('${o.count} منتج · ${money(o.total)}', style: ts(11, FontWeight.w800, C.blue)),
        ]),
        if (!finished) ...[
          const SizedBox(height: 12),
          Row(children: [
            if (!onWay)
              Expanded(
                child: GestureDetector(
                  onTap: () => _set(o, kOnWay),
                  child: Container(
                    height: 42,
                    decoration: BoxDecoration(color: C.blue, borderRadius: BorderRadius.circular(12)),
                    child: Center(
                      child: Text('خرج للتوصيل', style: ts(12, FontWeight.w800, Colors.white)),
                    ),
                  ),
                ),
              )
            else
              Expanded(
                child: GestureDetector(
                  onTap: () => _set(o, kDone),
                  child: Container(
                    height: 42,
                    decoration: BoxDecoration(color: const Color(0xFF1E9E5A), borderRadius: BorderRadius.circular(12)),
                    child: Center(
                      child: Text('تم التوصيل', style: ts(12, FontWeight.w800, Colors.white)),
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
