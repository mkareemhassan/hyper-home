import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'data.dart';
import 'remote.dart';
import 'store.dart';
import 'widgets.dart';

/// لوحة تحكم هايبر هوم — صفحة مستقلة على نفس الموقع: /#/admin

const kStatuses = <String>['جديد', 'جاري التحضير', 'مع المندوب', 'في الطريق', 'تم التسليم'];

Color statusColor(String s) {
  switch (s) {
    case 'جديد':
      return C.blue2;
    case 'جاري التحضير':
      return const Color(0xFFB8791A);
    case 'مع المندوب':
      return const Color(0xFF7A4DD1);
    case 'في الطريق':
      return const Color(0xFF0E9E8F);
    default:
      return const Color(0xFF1E9E5A);
  }
}

class AProduct {
  String id;
  String name;
  String cat;
  String img;
  String unit;
  int price;
  int? oldPrice;
  bool stock;
  AProduct({
    required this.id,
    required this.name,
    required this.cat,
    required this.img,
    required this.unit,
    required this.price,
    this.oldPrice,
    this.stock = true,
  });

  /// نسبة الخصم بتتحسب من السعرين. لو مفيش سعر قديم أو مش أكبر من الجديد، مفيش خصم.
  int get off => oldPrice == null || oldPrice == 0 || oldPrice! <= price
      ? 0
      : (((oldPrice! - price) / oldPrice!) * 100).round();
}

class AOrder {
  final int no;
  final String customer;
  final String phone;
  final String time;
  final int total;
  final int items;
  String status;
  String? courier;
  AOrder({
    required this.no,
    required this.customer,
    required this.phone,
    required this.time,
    required this.total,
    required this.items,
    required this.status,
    this.courier,
  });
}

class ACourier {
  final String id;
  final String username;
  final String name;
  final String phone;
  final String vehicle;
  int orders;
  bool online;
  ACourier({
    this.id = '',
    this.username = '',
    required this.name,
    required this.phone,
    required this.vehicle,
    this.orders = 0,
    this.online = true,
  });
}

/// كود خصم.
class ACoupon {
  final String id;
  String code;
  String kind; // percent | fixed
  int value;
  int minOrder;
  DateTime? expiresAt;
  int? usageLimit;
  int usedCount;
  bool active;
  ACoupon({
    this.id = '',
    required this.code,
    this.kind = 'percent',
    this.value = 0,
    this.minOrder = 0,
    this.expiresAt,
    this.usageLimit,
    this.usedCount = 0,
    this.active = true,
  });
}

/// حساب عميل مسجل من التطبيق (موبايل + اسم).
class ACustomer {
  final String phone;
  final String name;
  final DateTime createdAt;
  ACustomer({required this.phone, required this.name, required this.createdAt});
}

class AdminState extends ChangeNotifier {
  bool logged = false;
  String? loginError;
  /// هل الشاشة بتعرض بيانات السيرفر الحقيقية؟
  bool live = false;
  String? syncError;

  final List<AProduct> items = [];
  final List<Cat> categories = [];
  final List<AOrder> orders = [];
  final List<ACourier> couriers = [];
  final List<ACustomer> customers = [];
  final List<ACoupon> coupons = [];

  AdminState() {
    for (final p in products) {
      items.add(AProduct(id: p.id, name: p.name, cat: p.cat, img: p.img, unit: p.unit, price: p.price, oldPrice: p.oldPrice, stock: p.stock));
    }
    categories.addAll(cats);
    orders.addAll([
      AOrder(no: 10259, customer: 'كريم حسن', phone: '01206824928', time: 'اليوم 9:04 ص', total: 35, items: 1, status: 'جديد'),
      AOrder(no: 10258, customer: 'منى سعيد', phone: '01001234567', time: 'اليوم 8:40 ص', total: 140, items: 4, status: 'جاري التحضير'),
      AOrder(no: 10257, customer: 'أحمد فتحي', phone: '01112223334', time: 'اليوم 8:12 ص', total: 96, items: 3, status: 'مع المندوب'),
      AOrder(no: 10256, customer: 'سارة إبراهيم', phone: '01223334445', time: 'اليوم 7:55 ص', total: 210, items: 6, status: 'في الطريق'),
      AOrder(no: 10255, customer: 'يوسف عادل', phone: '01098887766', time: 'أمس 9:30 م', total: 78, items: 2, status: 'تم التسليم'),
      AOrder(no: 10254, customer: 'هالة محمود', phone: '01115556677', time: 'أمس 8:10 م', total: 320, items: 5, status: 'تم التسليم'),
    ]);
    couriers.addAll([
      ACourier(name: 'محمد عبد الله', phone: '0100 000 0000', vehicle: 'موتوسيكل - ٣٤٥٦', orders: 3),
      ACourier(name: 'مصطفى كامل', phone: '0111 222 3344', vehicle: 'موتوسيكل - ١٢٩٠', orders: 1),
      ACourier(name: 'حسن علي', phone: '0122 555 6677', vehicle: 'سيارة - ٧٧٨١', orders: 0, online: false),
      ACourier(name: 'إسلام رجب', phone: '0106 777 8899', vehicle: 'موتوسيكل - ٥٥٤٣', orders: 2),
    ]);
  }

  static String _fmtTime(DateTime d) {
    final now = DateTime.now();
    final local = d.toLocal();
    String hm() {
      final h = local.hour % 12 == 0 ? 12 : local.hour % 12;
      final mm = local.minute.toString().padLeft(2, '0');
      return '$h:$mm ${local.hour < 12 ? 'ص' : 'م'}';
    }

    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(local.year, local.month, local.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'اليوم ${hm()}';
    if (diff == 1) return 'أمس ${hm()}';
    return '${local.day}/${local.month} ${hm()}';
  }

  static int _noOf(String orderNumber) =>
      int.tryParse(RegExp(r'\d+').stringMatch(orderNumber) ?? '') ?? 0;

  /// يقرأ كل حاجة من السيرفر. لو فشل، بيسيب الديمو زي ما هو.
  Future<void> loadServer() async {
    final d = await remote.adminLoad();
    if (d == null) {
      live = false;
      syncError = remote.lastError;
      notifyListeners();
      return;
    }
    try {
      final catRows = (d['categories'] as List).cast<Map<String, dynamic>>();
      final proRows = (d['products'] as List).cast<Map<String, dynamic>>();
      final couRows = (d['couriers'] as List).cast<Map<String, dynamic>>();
      final ordRows = (d['orders'] as List).cast<Map<String, dynamic>>();

      categories
        ..clear()
        ..addAll(catRows.map((c) => Cat((c['name'] ?? '').toString(), (c['image'] ?? '').toString())));

      items.clear();
      for (final p in proRows) {
        final rel = p['categories'];
        items.add(AProduct(
          id: (p['code'] ?? '').toString(),
          name: (p['name'] ?? '').toString(),
          cat: rel is Map ? (rel['name'] ?? '').toString() : '',
          img: (p['image'] ?? '').toString(),
          unit: (p['unit'] ?? '').toString(),
          price: ((p['price'] as num?) ?? 0).round(),
          oldPrice: (p['old_price'] as num?)?.round(),
          stock: ((p['stock'] as num?) ?? 0) > 0,
        ));
      }

      couriers.clear();
      for (final c in couRows) {
        couriers.add(ACourier(
          id: (c['id'] ?? '').toString(),
          username: (c['username'] ?? '').toString(),
          name: (c['name'] ?? '').toString(),
          phone: (c['phone'] ?? '').toString(),
          vehicle: '',
          orders: 0,
          online: (c['status'] ?? '') == 'available',
        ));
      }

      orders.clear();
      for (final o in ordRows) {
        final its = (o['order_items'] as List?) ?? const [];
        final count = its.fold<int>(0, (a, e) => a + (((e as Map)['quantity'] as num?) ?? 0).toInt());
        final created = DateTime.tryParse((o['created_at'] ?? '').toString()) ?? DateTime.now();
        orders.add(AOrder(
          no: _noOf((o['order_number'] ?? '').toString()),
          customer: (o['customer_name'] ?? '').toString(),
          phone: (o['customer_phone'] ?? '').toString(),
          time: _fmtTime(created),
          total: ((o['total'] as num?) ?? 0).round(),
          items: count,
          status: _arFromDb((o['status'] ?? '').toString()),
          courier: o['couriers'] is Map ? ((o['couriers'] as Map)['name'] ?? '').toString() : null,
        ));
      }
      // عدد طلبات كل مندوب النهاردة بيتحسب من الطلبات نفسها،
      // مش رقم ثابت — قبل كده كان دايمًا ٠.
      for (final c in couriers) {
        c.orders = orders.where((o) => o.courier == c.name && _isToday(o)).length;
      }
      // الكوبونات
      final coups = await remote.adminCoupons();
      coupons
        ..clear()
        ..addAll((coups ?? const []).map((c) => ACoupon(
              id: (c['id'] ?? '').toString(),
              code: (c['code'] ?? '').toString(),
              kind: (c['kind'] ?? 'percent').toString(),
              value: ((c['value'] as num?) ?? 0).round(),
              minOrder: ((c['min_order'] as num?) ?? 0).round(),
              expiresAt: DateTime.tryParse((c['expires_at'] ?? '').toString())?.toLocal(),
              usageLimit: (c['usage_limit'] as num?)?.toInt(),
              usedCount: ((c['used_count'] as num?) ?? 0).toInt(),
              active: c['active'] == true,
            )));

      // حسابات العملاء: بتظهر لصاحب المتجر عشان يقدر يساعد اللي نسي كلمة السر.
      final custRows = await remote.adminCustomers();
      customers
        ..clear()
        ..addAll((custRows ?? const []).map((c) => ACustomer(
              phone: (c['phone'] ?? '').toString(),
              name: (c['name'] ?? '').toString(),
              createdAt: DateTime.tryParse((c['created_at'] ?? '').toString()) ?? DateTime.now(),
            )));

      live = true;
      syncError = null;
    } catch (e) {
      live = false;
      syncError = e.toString();
    }
    notifyListeners();
  }

  static String _arFromDb(String s) {
    switch (s) {
      case 'delivered':
        return 'تم التسليم';
      case 'cancelled':
        return 'ملغي';
      case 'preparing':
        return 'جاري التحضير';
      case 'on_the_way':
        return 'مع المندوب';
      case 'confirmed':
        return 'جاري التحضير';
      default:
        return 'جديد';
    }
  }

  static String _dbFromAr(String s) {
    switch (s) {
      case 'جاري التحضير':
        return 'preparing';
      case 'مع المندوب':
        return 'on_the_way';
      case 'في الطريق':
        return 'on_the_way';
      case 'تم التسليم':
        return 'delivered';
      case 'ملغي':
        return 'cancelled';
      default:
        return 'pending';
    }
  }

  /// هل الدخول الحالي بحساب حقيقي على السيرفر؟
  bool realAccount = false;

  Future<void> login(String email, String pass) async {
    final e = email.trim();
    final p = pass.trim();
    if (!e.contains('@') || p.length < 4) {
      loginError = 'اكتب إيميل صحيح وكلمة مرور ٤ حروف على الأقل';
      notifyListeners();
      return;
    }
    // الحساب الحقيقي الأول. لو السيرفر رفض، الديمو القديم بيفضل شغال
    // لحد ما نتأكد إن حساب المالك بيدخل، عشان مايتقفلش على صاحب المتجر.
    realAccount = await remote.adminSignIn(e, p);
    if (!realAccount) {
      logged = false;
      loginError = 'الإيميل أو كلمة المرور غلط';
      notifyListeners();
      return;
    }
    logged = true;
    loginError = null;
    notifyListeners();
  }

  void logout() {
    logged = false;
    notifyListeners();
  }

  int get openOrders => orders.where((o) => o.status != 'تم التسليم').length;

  bool _isToday(AOrder o) => o.time.startsWith('اليوم');

  int get todayOrders => orders.where(_isToday).length;

  int get todayRevenue => orders.where(_isToday).fold(0, (a, o) => a + o.total);

  /// التعديل مقفول طول ما السيرفر مش راد: الشاشة ساعتها بتعرض بيانات وهمية،
  /// وأي تغيير فيها بيضيع، فبنمنعه بدل ما اللي شغال عليها يفتكر إنه عدل حاجة حقيقية.
  bool get canEdit => live;

  void setStatus(AOrder o, String s) {
    if (!live) return;
    o.status = s;
    ordersApi.setStatus(o.no, s);
    remote.setStatus(o.no, s);
    notifyListeners();
  }

  void nextStatus(AOrder o) {
    final i = kStatuses.indexOf(o.status);
    if (i >= 0 && i < kStatuses.length - 1) setStatus(o, kStatuses[i + 1]);
  }

  /// إسناد الطلب لمندوب: بيتسجل على السيرفر وبيتحول الطلب لـ«مع المندوب» في نفس الخطوة.
  void assignCourier(AOrder o, ACourier c) {
    if (!live) return;
    o.courier = c.name;
    o.status = 'مع المندوب';
    if (live) remote.assignCourier(o.no, c.id);
    // إعادة حساب عدّاد كل مندوب في نفس اللحظة بدل ما يستنى إعادة تحميل الصفحة.
    _recountCouriers();
    notifyListeners();
  }

  void _recountCouriers() {
    for (final c in couriers) {
      c.orders = orders.where((o) => o.courier == c.name && _isToday(o)).length;
    }
  }

  List<AOrder> courierOrders(ACourier c) => orders.where((o) => o.courier == c.name).toList();

  int courierOpen(ACourier c) => courierOrders(c).where((o) => o.status != 'تم التسليم').length;

  Future<bool> setCourierPassword(ACourier c, String pass) async {
    if (!live || c.id.isEmpty) return false;
    return remote.setCourierPassword(c.id, pass);
  }

  /// إضافة مندوب جديد: بيتسجل في السيرفر، وبعد كده بنجيب الـ id بتاعه عشان نحط له كلمة المرور.
  Future<bool> addCourier({required String name, required String phone, required String username, required String password}) async {
    if (!live) {
      couriers.add(ACourier(name: name, phone: phone, username: username, vehicle: '', online: true));
      notifyListeners();
      return true;
    }
    final ok = await remote.saveCourierRow(row: {
      'name': name,
      'phone': phone,
      'username': username,
      'status': 'available',
    });
    if (!ok) return false;
    await loadServer();
    for (final c in couriers) {
      if (c.username == username) {
        await remote.setCourierPassword(c.id, password);
        break;
      }
    }
    notifyListeners();
    return true;
  }

  void saveProduct(AProduct p, {bool isNew = false}) {
    if (!live) return;
    if (isNew) items.insert(0, p);
    if (live) {
      final row = {
        'name': p.name,
        'price': p.price,
        'old_price': p.oldPrice,
        'unit': p.unit,
        'description': '',
        'image': p.img,
        'stock': p.stock ? 25 : 0,
        'is_active': true,
      };
      if (isNew) {
        remote.saveProductRow(row: row);
      } else {
        remote.saveProductRow(code: p.id, row: row);
      }
    }
    notifyListeners();
  }

  void deleteProduct(AProduct p) {
    if (!live) return;
    items.remove(p);
    if (live) remote.deleteProductRow(p.id);
    notifyListeners();
  }

  /// حفظ كوبون (جديد أو تعديل). بيرجع نص الخطأ أو null.
  Future<String?> saveCoupon(ACoupon c) async {
    final r = await remote.adminSaveCoupon({
      'p_id': c.id.isEmpty ? null : c.id,
      'p_code': c.code,
      'p_kind': c.kind,
      'p_value': c.value,
      'p_min_order': c.minOrder,
      'p_expires_at': c.expiresAt?.toUtc().toIso8601String(),
      'p_usage_limit': c.usageLimit,
      'p_active': c.active,
    });
    if (r == null) return 'مقدرتش أوصل للسيرفر، جرب تاني';
    if (r['ok'] != true) return (r['error'] ?? 'حصل خطأ').toString();
    await loadServer();
    return null;
  }

  Future<void> deleteCoupon(ACoupon c) async {
    await remote.adminDeleteCoupon(c.id);
    coupons.removeWhere((x) => x.id == c.id);
    notifyListeners();
  }

  /// كود استرجاع لعميل نسي كلمة السر: بيتقاله في التليفون،
  /// وهو اللي بيحط كلمة سر جديدة بنفسه. صاحب المتجر ما بيشوفهاش.
  Future<Map<String, dynamic>?> issueResetCode(String phone) => remote.adminIssueResetCode(phone);

  void addCategory(String name, String img) {
    if (!live) return;
    categories.add(Cat(name, img));
    if (live) remote.addCategoryRow(name, img);
    notifyListeners();
  }

  void deleteCategory(Cat c) {
    if (!live) return;
    categories.remove(c);
    if (live) remote.deleteCategoryRow(c.name);
    notifyListeners();
  }

  int countOf(String cat) => items.where((p) => p.cat == cat).length;

  void toggleCourier(ACourier c, bool v) {
    if (!live) return;
    c.online = v;
    // التبديل كان بيلون الشاشة بس. دلوقتي بيتحفظ على السيرفر فعلًا.
    if (live && c.id.isNotEmpty) {
      remote.saveCourierRow(id: c.id, row: {'status': v ? 'available' : 'off'});
    }
    notifyListeners();
  }
}

final admin = AdminState();

class AdminApp extends StatelessWidget {
  const AdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'لوحة تحكم هايبر هوم',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Cairo',
        scaffoldBackgroundColor: C.bg,
        colorScheme: ColorScheme.fromSeed(seedColor: C.blue),
        splashFactory: InkRipple.splashFactory,
      ),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: const AdminGate(),
    );
  }
}

class AdminGate extends StatelessWidget {
  const AdminGate({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: admin,
      builder: (context, _) => admin.logged ? const AdminHome() : const AdminLogin(),
    );
  }
}

// ============================== تسجيل دخول الإدارة ==============================

class AdminLogin extends StatefulWidget {
  const AdminLogin({super.key});
  @override
  State<AdminLogin> createState() => _AdminLoginState();
}

class _AdminLoginState extends State<AdminLogin> {
  final email = TextEditingController();
  final pass = TextEditingController();
  bool hide = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [C.navy, C.blue]),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Container(
              width: 420,
              padding: const EdgeInsets.all(26),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: PImg(Img.logo, height: 62)),
                  const SizedBox(height: 14),
                  Text('لوحة تحكم هايبر هوم', textAlign: TextAlign.center, style: ts(19, FontWeight.w900, C.ink)),
                  const SizedBox(height: 4),
                  Text('دخول فريق المتجر', textAlign: TextAlign.center, style: ts(12, FontWeight.w600, C.grey)),
                  const SizedBox(height: 22),
                  _label('الإيميل'),
                  _input(email, 'admin@hyperhome.eg', false),
                  const SizedBox(height: 14),
                  _label('كلمة المرور'),
                  _input(pass, '••••••', hide),
                  if (admin.loginError != null) ...[
                    const SizedBox(height: 12),
                    Row(children: [
                      const Icon(Icons.error_outline, size: 15, color: C.red),
                      const SizedBox(width: 5),
                      Expanded(child: Text(admin.loginError!, style: ts(11, FontWeight.w700, C.red))),
                    ]),
                  ],
                  const SizedBox(height: 18),
                  GestureDetector(
                    onTap: () => admin.login(email.text, pass.text),
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(color: C.blue, borderRadius: BorderRadius.circular(12)),
                      child: Center(child: Text('دخول', style: ts(14, FontWeight.w800, Colors.white))),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(10)),
                    child: Text('الدخول بحساب المتجر فقط. لو مش عندك حساب، كلم المسؤول.',
                        style: ts(10.5, FontWeight.w600, C.blue)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(t, style: ts(12, FontWeight.w700, C.ink)),
      );

  Widget _input(TextEditingController c, String hint, bool obscured) => Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: C.bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: C.line),
        ),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: c,
              obscureText: obscured,
              style: ts(13, FontWeight.w600, C.ink),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: ts(13, FontWeight.w500, C.grey),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          if (obscured)
            GestureDetector(
              onTap: () => setState(() => hide = !hide),
              child: Icon(hide ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18, color: C.grey),
            ),
        ]),
      );
}

// ============================== هيكل اللوحة ==============================

class AdminHome extends StatefulWidget {
  const AdminHome({super.key});
  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  int section = 0;

  /// تحديث تلقائي كل ١٥ ثانية: الطلب الجديد يظهر لصاحب المتجر من غير ما يعمل ريفريش.
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    // البيانات الحقيقية من السيرفر؛ لو فشل يفضل الديمو
    admin.loadServer();
    _poll = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!admin.logged) return;
      admin.loadServer();
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }
  static const names = ['الطلبات', 'المنتجات', 'الأقسام', 'المناديب', 'العملاء', 'الكوبونات'];
  static const icons = [Icons.receipt_long_outlined, Icons.inventory_2_outlined, Icons.category_outlined, Icons.delivery_dining_outlined, Icons.people_outline, Icons.local_offer_outlined];

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: admin,
      builder: (context, _) {
        return Scaffold(
          body: SafeArea(
            child: LayoutBuilder(builder: (context, c) {
              final wide = c.maxWidth >= 900;
              if (wide) {
                return Row(children: [
                  _side(),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(22),
                      child: Column(children: [if (!admin.live) _offlineBanner(), _page()]),
                    ),
                  ),
                ]);
              }
              return Column(children: [
                _mobileTop(),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(14),
                    child: Column(children: [if (!admin.live) _offlineBanner(), _page()]),
                  ),
                ),
              ]);
            }),
          ),
        );
      },
    );
  }

  /// شريط أحمر واضح أول ما السيرفر مايردّش: البيانات وهمية والتعديل مقفول.
  Widget _offlineBanner() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: C.red.withOpacity(0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: C.red.withOpacity(0.45)),
      ),
      child: Row(children: [
        const Icon(Icons.cloud_off_outlined, size: 20, color: C.red),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('البيانات دي مش حقيقية — السيرفر مش راد',
                style: ts(13, FontWeight.w900, C.red)),
            const SizedBox(height: 3),
            Text('اللي على الشاشة بيانات وهمية للعرض بس، وأي تعديل متوقف لحد ما الاتصال يرجع.',
                style: ts(11, FontWeight.w600, C.ink)),
          ]),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: () => admin.loadServer(),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(color: C.red, borderRadius: BorderRadius.circular(9)),
            child: Text('إعادة المحاولة', style: ts(11.5, FontWeight.w800, Colors.white)),
          ),
        ),
      ]),
    );
  }

  Widget _page() {
    switch (section) {
      case 1:
        return _productsPage();
      case 2:
        return _catsPage();
      case 3:
        return _couriersPage();
      case 4:
        return _customersPage();
      case 5:
        return _couponsPage();
      default:
        return _ordersPage();
    }
  }

  Widget _side() {
    return Container(
      width: 246,
      decoration: const BoxDecoration(color: C.navy),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
          child: Row(children: [
            Container(
              width: 42,
              height: 42,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: PImg(Img.logo, fit: BoxFit.contain),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('هايبر هوم', style: ts(15, FontWeight.w900, Colors.white)),
                Text('لوحة التحكم', style: ts(11, FontWeight.w600, Colors.white70)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 6),
        for (int i = 0; i < names.length; i++) _navItem(i),
        const Spacer(),
        Container(
          margin: const EdgeInsets.all(14),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: admin.live ? Colors.white.withOpacity(0.08) : C.red.withOpacity(0.22),
            borderRadius: BorderRadius.circular(12),
            border: admin.live ? null : Border.all(color: C.red.withOpacity(0.6)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(admin.live ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
                  size: 15, color: admin.live ? C.green : Colors.white),
              const SizedBox(width: 6),
              Text(admin.live ? 'متصل بالسيرفر' : 'السيرفر مش راد',
                  style: ts(12, FontWeight.w800, admin.live ? C.green : Colors.white)),
            ]),
            const SizedBox(height: 4),
            Text(
              admin.live
                  ? 'البيانات حقيقية وبتتسجل على السيرفر.'
                  : 'البيانات اللي على الشاشة وهمية مش حقيقية، والتعديل متوقف لحد ما الاتصال يرجع.',
              style: ts(10.5, FontWeight.w600, admin.live ? Colors.white70 : Colors.white),
            ),
            if (!admin.live) ...[
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => admin.loadServer(),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                  child: Center(child: Text('إعادة المحاولة', style: ts(11, FontWeight.w800, C.ink))),
                ),
              ),
            ],
          ]),
        ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: admin.logout,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
            child: Row(children: [
              const Icon(Icons.logout, size: 17, color: Colors.white70),
              const SizedBox(width: 8),
              Text('خروج', style: ts(12, FontWeight.w700, Colors.white70)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _navItem(int i) {
    final on = section == i;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => section = i),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: on ? C.blue : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(children: [
          Icon(icons[i], size: 18, color: on ? Colors.white : Colors.white70),
          const SizedBox(width: 9),
          Text(names[i], style: ts(13, FontWeight.w700, on ? Colors.white : Colors.white70)),
          const Spacer(),
          if (i == 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(color: on ? Colors.white : C.yellow, borderRadius: BorderRadius.circular(8)),
              child: Text('${admin.openOrders}', style: ts(10, FontWeight.w800, on ? C.blue : C.ink)),
            ),
        ]),
      ),
    );
  }

  Widget _mobileTop() {
    return Container(
      color: C.navy,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(children: [
        Row(children: [
          Container(
            width: 34,
            height: 34,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
            child: PImg(Img.logo, fit: BoxFit.contain),
          ),
          const SizedBox(width: 9),
          Text('لوحة تحكم هايبر هوم', style: ts(14, FontWeight.w900, Colors.white)),
          const Spacer(),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: admin.logout,
            child: const Icon(Icons.logout, size: 18, color: Colors.white70),
          ),
        ]),
        const SizedBox(height: 10),
        SizedBox(
          height: 34,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: names.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final on = section == i;
              return GestureDetector(
                onTap: () => setState(() => section = i),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: on ? C.blue : Colors.white.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Center(child: Text(names[i], style: ts(12, FontWeight.w700, Colors.white))),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }

  // ---------------------------------- الطلبات ----------------------------------

  Widget _ordersPage() {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _pageHead('الطلبات', 'تابع الطلبات وحرّكها من جديد لحد التسليم'),
      const SizedBox(height: 16),
      Wrap(spacing: 12, runSpacing: 12, children: [
        _stat('طلبات النهاردة', '${admin.todayOrders}', C.blue, Icons.receipt_long_outlined),
        _stat('إيراد النهاردة', money(admin.todayRevenue), const Color(0xFF1E9E5A), Icons.payments_outlined),
        _stat('طلبات لسه شغالة', '${admin.openOrders}', const Color(0xFFB8791A), Icons.local_shipping_outlined),
      ]),
      const SizedBox(height: 16),
      _panel(
        title: 'كل الطلبات',
        child: _tableWrap([
          _headRow(['الطلب', 'العميل', 'الوقت', 'الإجمالي', 'الحالة', 'المندوب', 'تحريك الحالة'],
              flexes: const [12, 18, 12, 10, 14, 16, 18]),
          for (final o in admin.orders) _orderRow(o),
        ]),
      ),
    ]);
  }

  Widget _orderRow(AOrder o) {
    final idx = kStatuses.indexOf(o.status);
    final next = idx >= 0 && idx < kStatuses.length - 1 ? kStatuses[idx + 1] : null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _orderSheet(o),
      child: Container(
      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.line))),
      child: Row(children: [
        Expanded(flex: 12, child: Text('#${o.no}', style: ts(12.5, FontWeight.w800, C.ink))),
        Expanded(
          flex: 18,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(o.customer, style: ts(12.5, FontWeight.w700, C.ink)),
            Text('${o.items} أصناف · ${o.phone}', style: ts(10.5, FontWeight.w500, C.grey)),
          ]),
        ),
        Expanded(flex: 12, child: Text(o.time, style: ts(11.5, FontWeight.w600, C.grey))),
        Expanded(flex: 10, child: Text(money(o.total), style: ts(12.5, FontWeight.w800, C.ink))),
        Expanded(flex: 14, child: Align(alignment: Alignment.centerRight, child: _chip(o.status))),
        Expanded(flex: 16, child: Align(alignment: Alignment.centerRight, child: _courierPick(o))),
        Expanded(
          flex: 18,
          child: Row(children: [
            if (next != null)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => admin.nextStatus(o),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(color: C.blue, borderRadius: BorderRadius.circular(9)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.arrow_back, size: 13, color: Colors.white),
                    const SizedBox(width: 5),
                    Text(next, style: ts(11, FontWeight.w800, Colors.white)),
                  ]),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(9)),
                child: Text('مكتمل', style: ts(11, FontWeight.w800, C.blue)),
              ),
            const SizedBox(width: 6),
            PopupMenuButton<String>(
              tooltip: 'تغيير الحالة',
              onSelected: (v) => admin.setStatus(o, v),
              itemBuilder: (context) => [
                for (final s in kStatuses) PopupMenuItem(value: s, child: Text(s, style: ts(12, FontWeight.w600, C.ink))),
              ],
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(9), border: Border.all(color: C.line)),
                child: const Icon(Icons.expand_more, size: 16, color: C.grey),
              ),
            ),
          ]),
        ),
      ]),
      ),
    );
  }

  /// تفاصيل الطلب + إسناد المندوب من شاشة واحدة.
  /// الجدول العريض مش بيتقرأ على الموبايل، فالضغط على أي طلب بيفتح الكارت ده.
  Future<void> _orderSheet(AOrder o) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AnimatedBuilder(
        animation: admin,
        builder: (ctx, _) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('طلب #${o.no}', style: ts(16, FontWeight.w900, C.ink)),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${o.customer} · ${o.phone}', style: ts(12.5, FontWeight.w600, C.grey)),
                const SizedBox(height: 4),
                Text('${o.items} أصناف · ${money(o.total)} · ${o.time}', style: ts(12, FontWeight.w600, C.grey)),
                const SizedBox(height: 14),
                Text('المندوب', style: ts(12.5, FontWeight.w800, C.ink)),
                const SizedBox(height: 8),
                if (admin.couriers.isEmpty)
                  Text('مفيش مناديب مسجلين', style: ts(11.5, FontWeight.w600, C.grey))
                else
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final c in admin.couriers)
                      GestureDetector(
                        onTap: () {
                          admin.assignCourier(o, c);
                          Navigator.of(ctx).pop();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                          decoration: BoxDecoration(
                            color: o.courier == c.name ? const Color(0xFFF1EBFB) : C.bg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: o.courier == c.name ? const Color(0xFFD9C9F2) : C.line),
                          ),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(c.name, style: ts(12, FontWeight.w800, C.ink)),
                            Text(c.phone, style: ts(10, FontWeight.w500, C.grey)),
                          ]),
                        ),
                      ),
                  ]),
                const SizedBox(height: 16),
                Text('الحالة', style: ts(12.5, FontWeight.w800, C.ink)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final s in kStatuses)
                    GestureDetector(
                      onTap: () {
                        admin.setStatus(o, s);
                        Navigator.of(ctx).pop();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: o.status == s ? C.blue : C.bg,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: o.status == s ? C.blue : C.line),
                        ),
                        child: Text(s, style: ts(11, FontWeight.w700, o.status == s ? Colors.white : C.ink)),
                      ),
                    ),
                ]),
              ]),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('تم', style: ts(13, FontWeight.w800, C.blue)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _courierPick(AOrder o) {
    if (admin.couriers.isEmpty) {
      return Text('مفيش مناديب', style: ts(10.5, FontWeight.w600, C.grey));
    }
    final has = (o.courier ?? '').isNotEmpty;
    return PopupMenuButton<String>(
      tooltip: 'إسناد الطلب لمندوب',
      color: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 10,
      offset: const Offset(0, 42),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onSelected: (v) {
        for (final c in admin.couriers) {
          if (c.name == v) {
            admin.assignCourier(o, c);
            break;
          }
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          enabled: false,
          height: 30,
          child: Text('اختار المندوب', style: ts(10.5, FontWeight.w800, C.grey)),
        ),
        for (final c in admin.couriers)
          PopupMenuItem(
            value: c.name,
            height: 48,
            child: Row(children: [
              Container(
                width: 30,
                height: 30,
                decoration: const BoxDecoration(color: Color(0xFFEAF1FE), shape: BoxShape.circle),
                child: Center(
                  child: Text(c.name.isEmpty ? '؟' : c.name.substring(0, 1),
                      style: ts(12, FontWeight.w900, C.blue)),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(c.name, style: ts(12, FontWeight.w800, C.ink)),
                  Text(c.phone, style: ts(10, FontWeight.w500, C.grey)),
                ]),
              ),
              if (o.courier == c.name) const Icon(Icons.check_circle, size: 16, color: Color(0xFF1FA463)),
            ]),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: has ? const Color(0xFFF1EBFB) : C.bg,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: has ? const Color(0xFFD9C9F2) : C.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.two_wheeler_outlined, size: 13, color: Color(0xFF7A4DD1)),
          const SizedBox(width: 5),
          Text(has ? o.courier! : 'تعيين مندوب',
              style: ts(10.5, FontWeight.w800, const Color(0xFF7A4DD1))),
        ]),
      ),
    );
  }

  // ---------------------------------- المنتجات ----------------------------------

  Widget _productsPage() {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _pageHead('المنتجات', '${admin.items.length} منتج · ضيف، عدّل، امسح', action: 'منتج جديد', onAction: () => _productDialog()),
      const SizedBox(height: 16),
      _panel(
        title: 'قائمة المنتجات',
        child: _tableWrap([
          _headRow(['الصورة', 'المنتج', 'القسم', 'السعر', 'المخزون', 'إجراءات']),
          for (final p in admin.items) _productRow(p),
        ]),
      ),
    ]);
  }

  Widget _productRow(AProduct p) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.line))),
      child: Row(children: [
        Expanded(
          flex: 10,
          child: Align(alignment: Alignment.centerRight, child: PImg(p.img, width: 42, height: 42, radius: BorderRadius.circular(10))),
        ),
        Expanded(
          flex: 26,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.name, style: ts(12.5, FontWeight.w800, C.ink)),
            Text('${p.unit} · ${p.id}', style: ts(10.5, FontWeight.w500, C.grey)),
          ]),
        ),
        Expanded(flex: 18, child: Text(p.cat, style: ts(11.5, FontWeight.w600, C.grey))),
        Expanded(flex: 12, child: Text(money(p.price), style: ts(12.5, FontWeight.w800, C.ink))),
        Expanded(
          flex: 14,
          child: Align(
            alignment: Alignment.centerRight,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Transform.scale(scale: 0.75, child: Switch(value: p.stock, onChanged: (v) => setState(() => p.stock = v))),
              Text(p.stock ? 'متاح' : 'خلص', style: ts(10.5, FontWeight.w700, p.stock ? const Color(0xFF1E9E5A) : C.red)),
            ]),
          ),
        ),
        Expanded(
          flex: 18,
          child: Row(children: [
            _iconBtn(Icons.edit_outlined, C.blue, () => _productDialog(p: p)),
            const SizedBox(width: 8),
            _iconBtn(Icons.delete_outline, C.red, () => admin.deleteProduct(p)),
          ]),
        ),
      ]),
    );
  }

  Future<void> _productDialog({AProduct? p, String? presetCat}) async {
    final isNew = p == null;
    final name = TextEditingController(text: p?.name ?? '');
    final price = TextEditingController(text: p == null ? '' : '${p.price}');
    final oldP = TextEditingController(text: p?.oldPrice == null ? '' : '${p!.oldPrice}');
    final unit = TextEditingController(text: p?.unit ?? 'كيلو');
    final img = TextEditingController(text: p?.img ?? 'assets/products/tomato.jpg');
    var cat = p?.cat ?? presetCat ?? (admin.categories.isEmpty ? 'خضار وفاكهة' : admin.categories.first.name);
    var stock = p?.stock ?? true;
    var uploading = false;
    String? uploadErr;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Container(
            width: 520,
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Text(isNew ? 'منتج جديد' : 'تعديل منتج', style: ts(16, FontWeight.w900, C.ink)),
                const SizedBox(height: 16),
                _formField('اسم المنتج', name),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: _formField('السعر قبل الخصم (ج.م)', oldP, number: true)),
                  const SizedBox(width: 10),
                  Expanded(child: _formField('السعر بعد الخصم (ج.م)', price, number: true)),
                ]),
                const SizedBox(height: 6),
                Text('لو مليت السعرين، نسبة الخصم بتتحسب لوحدها. لو سبت الأول فاضي مفيش خصم.',
                    style: ts(10.5, FontWeight.w600, C.grey)),
                const SizedBox(height: 12),
                _formField('الوحدة', unit),
                const SizedBox(height: 12),
                Text('القسم', style: ts(11.5, FontWeight.w700, C.ink)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(10), border: Border.all(color: C.line)),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: admin.categories.any((c) => c.name == cat) ? cat : null,
                      isExpanded: true,
                      items: [
                        for (final c in admin.categories)
                          DropdownMenuItem(value: c.name, child: Text(c.name, style: ts(12, FontWeight.w600, C.ink))),
                      ],
                      onChanged: (v) => setLocal(() => cat = v ?? cat),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _formField('رابط الصورة (أو مسار أصل)', img),
                const SizedBox(height: 8),
                Row(children: [
                  GestureDetector(
                    onTap: () async {
                      final picked = await ImagePicker().pickImage(
                          source: ImageSource.gallery, imageQuality: 80, maxWidth: 1200);
                      if (picked == null) return;
                      final bytes = await picked.readAsBytes();
                      setLocal(() => uploading = true);
                      final url = await remote.uploadProductImage(bytes, picked.name);
                      if (!mounted) return;
                      setLocal(() => uploading = false);
                      if (url == null) {
                        setLocal(() => uploadErr = 'مقدرتش أرفع الصورة، جرب تاني');
                        return;
                      }
                      img.text = url;
                      setLocal(() => uploadErr = null);
                    },
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF1FF),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFC9DBFF)),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.upload_file_outlined, size: 16, color: C.blue),
                        const SizedBox(width: 6),
                        Text(uploading ? 'بيرفع...' : 'ارفع صورة من الجهاز',
                            style: ts(11.5, FontWeight.w800, C.blue)),
                      ]),
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (uploadErr != null)
                    Expanded(child: Text(uploadErr!, style: ts(10.5, FontWeight.w700, C.red))),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  PImg(img.text, width: 54, height: 54, radius: BorderRadius.circular(10)),
                  const SizedBox(width: 10),
                  Text('المعاينة', style: ts(11, FontWeight.w600, C.grey)),
                  const Spacer(),
                  Text('متاح في المخزون', style: ts(11.5, FontWeight.w700, C.ink)),
                  Switch(value: stock, onChanged: (v) => setLocal(() => stock = v)),
                ]),
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        final pr = int.tryParse(price.text.trim()) ?? 0;
                        final oldRaw = int.tryParse(oldP.text.trim()) ?? 0;
                        final old = oldRaw > pr && pr > 0 ? oldRaw : null;
                        if (name.text.trim().isEmpty || pr <= 0) return;
                        if (isNew) {
                          admin.saveProduct(
                            AProduct(
                              id: 'p${100 + admin.items.length}',
                              name: name.text.trim(),
                              cat: cat,
                              img: img.text.trim(),
                              unit: unit.text.trim(),
                              price: pr,
                              oldPrice: old,
                              stock: stock,
                            ),
                            isNew: true,
                          );
                        } else {
                          p!.name = name.text.trim();
                          p.price = pr;
                          p.oldPrice = old;
                          p.cat = cat;
                          p.unit = unit.text.trim();
                          p.img = img.text.trim();
                          p.stock = stock;
                          admin.saveProduct(p!);
                        }
                        Navigator.of(ctx).pop();
                      },
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(color: C.blue, borderRadius: BorderRadius.circular(11)),
                        child: Center(child: Text(isNew ? 'إضافة المنتج' : 'حفظ التعديل', style: ts(13, FontWeight.w800, Colors.white))),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: () => Navigator.of(ctx).pop(),
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(11), border: Border.all(color: C.line)),
                      child: Center(child: Text('إلغاء', style: ts(13, FontWeight.w700, C.grey))),
                    ),
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------- العملاء ----------------------------------

  Widget _customersPage() {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _pageHead('العملاء', '${admin.customers.length} حساب مسجل · التسجيل برقم الموبايل'),
      const SizedBox(height: 16),
      _panel(
        title: 'حسابات العملاء',
        child: admin.customers.isEmpty
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Text('مفيش حسابات لسه. أول عميل يعمل حساب من التطبيق هيظهر هنا.',
                    style: ts(12, FontWeight.w600, C.grey)),
              )
            : _tableWrap([
                _headRow(['الموبايل', 'الاسم', 'تاريخ التسجيل', 'إجراءات'], flexes: [26, 30, 24, 20]),
                for (final c in admin.customers) _customerRow(c),
              ]),
      ),
    ]);
  }

  Widget _customerRow(ACustomer c) {
    final d = c.createdAt.toLocal();
    final date = '${d.day}/${d.month}/${d.year}';
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.line))),
      child: Row(children: [
        Expanded(flex: 26, child: Text(c.phone, style: ts(12.5, FontWeight.w800, C.ink))),
        Expanded(flex: 30, child: Text(c.name.isEmpty ? '—' : c.name, style: ts(12, FontWeight.w600, C.ink))),
        Expanded(flex: 24, child: Text(date, style: ts(11.5, FontWeight.w600, C.grey))),
        Expanded(
          flex: 20,
          child: Align(
            alignment: Alignment.centerRight,
            child: GestureDetector(
              onTap: () => _resetCodeDialog(c),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF1FF),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: const Color(0xFFC9DBFF)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.lock_reset_outlined, size: 14, color: C.blue),
                  const SizedBox(width: 5),
                  Text('كود استرجاع', style: ts(10.5, FontWeight.w800, C.blue)),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  /// صاحب المتجر بيطلع كود للعميل اللي نسي كلمة السر ويقوله له في التليفون.
  /// الكود مرة واحدة، وبينتهي بعد نص ساعة، والعميل هو اللي بيحط كلمة السر.
  Future<void> _resetCodeDialog(ACustomer c) async {
    String? err;
    Map<String, dynamic>? issued;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Container(
            width: 440,
            padding: const EdgeInsets.all(20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('كود استرجاع كلمة السر', style: ts(16, FontWeight.w900, C.ink)),
              const SizedBox(height: 6),
              Text('للعميل ${c.name.isEmpty ? c.phone : c.name} — ${c.phone}',
                  style: ts(11.5, FontWeight.w600, C.grey)),
              const SizedBox(height: 14),
              if (issued == null)
                Text('اضغط الزرار وهنطلع كود من ٦ أرقام. قوله للعميل في التليفون، وهو بيحط كلمة سر جديدة بنفسه.',
                    style: ts(11.5, FontWeight.w600, C.ink)),
              if (issued != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF1FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFC9DBFF)),
                  ),
                  child: Center(
                    child: Text('${issued!['code']}',
                        style: ts(30, FontWeight.w900, C.blue)),
                  ),
                ),
                const SizedBox(height: 10),
                Text('الكود صالح ${issued!['expires_in_minutes'] ?? 30} دقيقة، وبيشتغل مرة واحدة بس. '
                    'قول الرقم ده للعميل في التليفون، ولو خلص وقته اطلب كود جديد.',
                    style: ts(11, FontWeight.w600, C.grey)),
              ],
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(err!, style: ts(11, FontWeight.w700, C.red)),
              ],
              const SizedBox(height: 18),
              Row(children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () async {
                      final r = await admin.issueResetCode(c.phone);
                      if (!mounted) return;
                      if (r == null) {
                        setLocal(() => err = 'مقدرتش أوصل للسيرفر، جرب تاني');
                        return;
                      }
                      if (r['ok'] != true) {
                        setLocal(() => err = (r['error'] ?? 'حصل خطأ').toString());
                        return;
                      }
                      setLocal(() {
                        issued = r;
                        err = null;
                      });
                    },
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(color: C.blue, borderRadius: BorderRadius.circular(11)),
                      child: Center(
                        child: Text(issued == null ? 'اطلع كود' : 'كود جديد',
                            style: ts(13, FontWeight.w800, Colors.white)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () => Navigator.of(ctx).pop(),
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(11), border: Border.all(color: C.line)),
                    child: Center(child: Text('تم', style: ts(13, FontWeight.w700, C.grey))),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  // ---------------------------------- الكوبونات ----------------------------------

  Widget _couponsPage() {
    final live = admin.coupons.where((c) => c.active).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _pageHead('الكوبونات', '$live كوبون شغال من ${admin.coupons.length}',
          action: 'كوبون جديد', onAction: () => _couponDialog()),
      const SizedBox(height: 16),
      _panel(
        title: 'أكواد الخصم',
        child: admin.coupons.isEmpty
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Text('مفيش أكواد لسه. اعمل كود وحدد نسبته أو مبلغه.',
                    style: ts(12, FontWeight.w600, C.grey)),
              )
            : _tableWrap([
                _headRow(['الكود', 'الخصم', 'أقل طلب', 'الاستخدام', 'الحالة', 'إجراءات'],
                    flexes: [20, 18, 16, 18, 12, 16]),
                for (final c in admin.coupons) _couponRow(c),
              ]),
      ),
    ]);
  }

  Widget _couponRow(ACoupon c) {
    final disc = c.kind == 'percent' ? '${c.value}%' : '${c.value} ج.م';
    final use = c.usageLimit == null ? '${c.usedCount} / مفتوح' : '${c.usedCount} / ${c.usageLimit}';
    final expired = c.expiresAt != null && c.expiresAt!.isBefore(DateTime.now());
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.line))),
      child: Row(children: [
        Expanded(flex: 20, child: Text(c.code, style: ts(12.5, FontWeight.w900, C.ink))),
        Expanded(flex: 18, child: Text(disc, style: ts(12, FontWeight.w800, C.blue))),
        Expanded(flex: 16, child: Text(c.minOrder == 0 ? '—' : '${c.minOrder} ج.م', style: ts(11.5, FontWeight.w600, C.grey))),
        Expanded(flex: 18, child: Text(use, style: ts(11.5, FontWeight.w600, C.grey))),
        Expanded(
          flex: 12,
          child: Text(expired ? 'منتهي' : (c.active ? 'شغال' : 'موقوف'),
              style: ts(11, FontWeight.w800, expired ? C.red : (c.active ? const Color(0xFF1E9E5A) : C.grey))),
        ),
        Expanded(
          flex: 16,
          child: Row(children: [
            _iconBtn(Icons.edit_outlined, C.blue, () => _couponDialog(c: c)),
            const SizedBox(width: 8),
            _iconBtn(Icons.delete_outline, C.red, () => admin.deleteCoupon(c)),
          ]),
        ),
      ]),
    );
  }

  Future<void> _couponDialog({ACoupon? c}) async {
    final isNew = c == null;
    final code = TextEditingController(text: c?.code ?? '');
    final value = TextEditingController(text: c == null ? '' : '${c.value}');
    final minOrder = TextEditingController(text: c == null ? '0' : '${c.minOrder}');
    final limit = TextEditingController(text: c?.usageLimit == null ? '' : '${c!.usageLimit}');
    var kind = c?.kind ?? 'percent';
    var active = c?.active ?? true;
    String? err;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Container(
            width: 460,
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(isNew ? 'كوبون جديد' : 'تعديل كوبون', style: ts(16, FontWeight.w900, C.ink)),
                const SizedBox(height: 16),
                _formField('الكود', code),
                const SizedBox(height: 12),
                Text('نوع الخصم', style: ts(11.5, FontWeight.w700, C.ink)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(10), border: Border.all(color: C.line)),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: kind,
                      isExpanded: true,
                      items: const [
                        DropdownMenuItem(value: 'percent', child: Text('نسبة %')),
                        DropdownMenuItem(value: 'fixed', child: Text('مبلغ ثابت (ج.م)')),
                      ],
                      onChanged: (v) => setLocal(() => kind = v ?? 'percent'),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: _formField(kind == 'percent' ? 'النسبة %' : 'المبلغ (ج.م)', value, number: true)),
                  const SizedBox(width: 10),
                  Expanded(child: _formField('أقل قيمة طلب', minOrder, number: true)),
                ]),
                const SizedBox(height: 12),
                _formField('أقصى عدد استخدامات (فاضي = مفتوح)', limit, number: true),
                const SizedBox(height: 12),
                Row(children: [
                  Transform.scale(scale: 0.8, child: Switch(value: active, onChanged: (v) => setLocal(() => active = v))),
                  Text(active ? 'شغال' : 'موقوف', style: ts(11.5, FontWeight.w700, active ? const Color(0xFF1E9E5A) : C.grey)),
                ]),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!, style: ts(11, FontWeight.w700, C.red)),
                ],
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () async {
                        final cc = ACoupon(
                          id: c?.id ?? '',
                          code: code.text.trim().toUpperCase(),
                          kind: kind,
                          value: int.tryParse(value.text.trim()) ?? 0,
                          minOrder: int.tryParse(minOrder.text.trim()) ?? 0,
                          expiresAt: c?.expiresAt,
                          usageLimit: limit.text.trim().isEmpty ? null : int.tryParse(limit.text.trim()),
                          usedCount: c?.usedCount ?? 0,
                          active: active,
                        );
                        if (cc.code.length < 2 || cc.value <= 0) {
                          setLocal(() => err = 'اكتب الكود وقيمة الخصم');
                          return;
                        }
                        final e = await admin.saveCoupon(cc);
                        if (!mounted) return;
                        if (e != null) {
                          setLocal(() => err = e);
                          return;
                        }
                        Navigator.of(ctx).pop();
                        setState(() {});
                      },
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(color: C.blue, borderRadius: BorderRadius.circular(11)),
                        child: Center(child: Text(isNew ? 'إضافة الكوبون' : 'حفظ التعديل', style: ts(13, FontWeight.w800, Colors.white))),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: () => Navigator.of(ctx).pop(),
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(11), border: Border.all(color: C.line)),
                      child: Center(child: Text('إلغاء', style: ts(13, FontWeight.w700, C.grey))),
                    ),
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _formField(String label, TextEditingController c, {bool number = false}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: ts(11.5, FontWeight.w700, C.ink)),
      const SizedBox(height: 6),
      Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(10), border: Border.all(color: C.line)),
        child: Center(
          child: TextField(
            controller: c,
            keyboardType: number ? TextInputType.number : TextInputType.text,
            style: ts(12.5, FontWeight.w600, C.ink),
            decoration: const InputDecoration(border: InputBorder.none, isDense: true),
          ),
        ),
      ),
    ]);
  }

  // ---------------------------------- الأقسام ----------------------------------

  Widget _catsPage() {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _pageHead('الأقسام', '${admin.categories.length} قسم في المتجر', action: 'قسم جديد', onAction: _catDialog),
      const SizedBox(height: 16),
      _panel(
        title: 'أقسام المتجر',
        child: Wrap(spacing: 12, runSpacing: 12, children: [
          for (final c in admin.categories) _catCard(c),
        ]),
      ),
    ]);
  }

  Widget _catCard(Cat c) {
    return GestureDetector(
      onTap: () => _catProducts(c),
      child: Container(
      width: 232,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
      child: Row(children: [
        PImg(c.img, width: 46, height: 46, radius: BorderRadius.circular(11)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.name, style: ts(12.5, FontWeight.w800, C.ink)),
            Text('${admin.countOf(c.name)} منتج', style: ts(10.5, FontWeight.w600, C.grey)),
          ]),
        ),
        _iconBtn(Icons.delete_outline, C.red, () => admin.deleteCategory(c)),
      ]),
      ),
    );
  }

  /// منتجات قسم واحد من الداشبورد + إضافة منتج جواه على طول.
  Future<void> _catProducts(Cat c) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Container(
          width: 520,
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(c.name, style: ts(16, FontWeight.w900, C.ink))),
              Text('${admin.countOf(c.name)} منتج', style: ts(11, FontWeight.w600, C.grey)),
            ]),
            const SizedBox(height: 14),
            GestureDetector(
              onTap: () async {
                Navigator.of(ctx).pop();
                await _productDialog(presetCat: c.name);
                if (mounted) setState(() {});
              },
              child: Container(
                height: 40,
                decoration: BoxDecoration(color: C.blue, borderRadius: BorderRadius.circular(10)),
                child: Center(child: Text('منتج جديد في ${c.name}', style: ts(12, FontWeight.w800, Colors.white))),
              ),
            ),
            const SizedBox(height: 14),
            Flexible(
              child: SingleChildScrollView(
                child: Column(children: [
                  for (final p in admin.items.where((x) => x.cat == c.name))
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(10), border: Border.all(color: C.line)),
                      child: Row(children: [
                        PImg(p.img, width: 38, height: 38, radius: BorderRadius.circular(9)),
                        const SizedBox(width: 10),
                        Expanded(child: Text(p.name, style: ts(12, FontWeight.w700, C.ink))),
                        Text(money(p.price), style: ts(11.5, FontWeight.w800, C.ink)),
                      ]),
                    ),
                  if (admin.countOf(c.name) == 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text('مفيش منتجات في القسم ده لسه', style: ts(12, FontWeight.w600, C.grey)),
                    ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _catDialog() async {
    final name = TextEditingController();
    final img = TextEditingController(text: 'assets/products/tomato.jpg');
    var uploading = false;
    String? uploadErr;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          void safeSet(VoidCallback fn) {
            try {
              setLocal(fn);
            } catch (_) {}
          }

          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: Container(
              width: 420,
              padding: const EdgeInsets.all(20),
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('قسم جديد', style: ts(16, FontWeight.w900, C.ink)),
                  const SizedBox(height: 16),
                  _formField('اسم القسم', name),
                  const SizedBox(height: 12),
                  _formField('رابط صورة القسم', img),
                  const SizedBox(height: 8),
                  Row(children: [
                    GestureDetector(
                      onTap: () async {
                        final picked = await ImagePicker().pickImage(
                            source: ImageSource.gallery, imageQuality: 80, maxWidth: 1200);
                        if (picked == null) return;
                        final bytes = await picked.readAsBytes();
                        safeSet(() => uploading = true);
                        final url = await remote.uploadProductImage(bytes, picked.name);
                        safeSet(() => uploading = false);
                        if (url == null) {
                          safeSet(() => uploadErr = 'مقدرتش أرفع الصورة، جرب تاني');
                          return;
                        }
                        img.text = url;
                        safeSet(() => uploadErr = null);
                      },
                      child: Container(
                        height: 38,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF1FF),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFC9DBFF)),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.upload_file_outlined, size: 16, color: C.blue),
                          const SizedBox(width: 6),
                          Text(uploading ? 'بيرفع...' : 'ارفع صورة من الجهاز',
                              style: ts(11.5, FontWeight.w800, C.blue)),
                        ]),
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (uploadErr != null)
                      Expanded(child: Text(uploadErr!, style: ts(10.5, FontWeight.w700, C.red))),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    if (img.text.trim().isNotEmpty)
                      PImg(img.text, width: 54, height: 54, radius: BorderRadius.circular(10)),
                    if (img.text.trim().isNotEmpty) const SizedBox(width: 10),
                    Text('المعاينة', style: ts(11, FontWeight.w600, C.grey)),
                  ]),
                  const SizedBox(height: 18),
                  Row(children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          if (name.text.trim().isEmpty) return;
                          admin.addCategory(name.text.trim(), img.text.trim());
                          Navigator.of(ctx).pop();
                        },
                        child: Container(
                          height: 44,
                          decoration: BoxDecoration(color: C.blue, borderRadius: BorderRadius.circular(11)),
                          child: Center(child: Text('إضافة', style: ts(13, FontWeight.w800, Colors.white))),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: () => Navigator.of(ctx).pop(),
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(11), border: Border.all(color: C.line)),
                        child: Center(child: Text('إلغاء', style: ts(13, FontWeight.w700, C.grey))),
                      ),
                    ),
                  ]),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------- المناديب ----------------------------------

  Widget _couriersPage() {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _pageHead('المناديب', '${admin.couriers.where((c) => c.online).length} مندوب متاح من ${admin.couriers.length}',
          action: 'مندوب جديد', onAction: _courierDialog),
      const SizedBox(height: 16),
      _panel(
        title: 'فريق التوصيل',
        child: Wrap(spacing: 12, runSpacing: 12, children: [
          for (final c in admin.couriers) _courierCard(c),
        ]),
      ),
    ]);
  }

  /// إضافة مندوب من الشاشة: اسم، موبايل، اسم دخول، وكلمة مرور.
  Future<void> _courierDialog() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final user = TextEditingController();
    final pass = TextEditingController();
    String? err;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Container(
            width: 460,
            padding: const EdgeInsets.all(20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('مندوب جديد', style: ts(16, FontWeight.w900, C.ink)),
              const SizedBox(height: 16),
              _formField('اسم المندوب', name),
              const SizedBox(height: 12),
              _formField('الموبايل', phone, number: true),
              const SizedBox(height: 12),
              _formField('اسم الدخول (إنجليزي)', user),
              const SizedBox(height: 12),
              _formField('كلمة المرور (6 حروف على الأقل)', pass),
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(err!, style: ts(11, FontWeight.w700, C.red)),
              ],
              const SizedBox(height: 18),
              Row(children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () async {
                      final n = name.text.trim();
                      final ph = phone.text.trim();
                      final u = user.text.trim();
                      final pw = pass.text.trim();
                      if (n.isEmpty || ph.isEmpty || u.isEmpty || pw.length < 6) {
                        setLocal(() => err = 'املأ الاسم والموبايل واسم الدخول، وكلمة مرور 6 حروف على الأقل');
                        return;
                      }
                      if (admin.couriers.any((c) => c.username == u)) {
                        setLocal(() => err = 'اسم الدخول ده مستخدم بالفعل');
                        return;
                      }
                      Navigator.of(ctx).pop();
                      final ok = await admin.addCourier(name: n, phone: ph, username: u, password: pw);
                      if (!mounted) return;
                      setState(() {});
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(ok ? 'تمت إضافة $n' : 'مقدرتش أضيف المندوب، جرب تاني',
                            style: ts(12, FontWeight.w700, Colors.white)),
                        backgroundColor: ok ? const Color(0xFF1FA463) : C.red,
                      ));
                    },
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(color: C.blue, borderRadius: BorderRadius.circular(11)),
                      child: Center(child: Text('إضافة المندوب', style: ts(13, FontWeight.w800, Colors.white))),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () => Navigator.of(ctx).pop(),
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(11), border: Border.all(color: C.line)),
                    child: Center(child: Text('إلغاء', style: ts(13, FontWeight.w700, C.grey))),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _courierCard(ACourier c) {
    final assigned = admin.courierOrders(c);
    return Container(
      width: 268,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: C.soft, shape: BoxShape.circle),
            child: Center(child: Text(c.name.substring(0, 1), style: ts(16, FontWeight.w900, C.blue))),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.name, style: ts(13, FontWeight.w800, C.ink)),
              Text(c.phone, style: ts(10.5, FontWeight.w600, C.grey)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: c.online ? const Color(0xFFE6F6EC) : const Color(0xFFFDECEC),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(c.online ? 'متاح' : 'مش متاح',
                style: ts(10, FontWeight.w800, c.online ? const Color(0xFF1E9E5A) : C.red)),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          const Icon(Icons.two_wheeler_outlined, size: 15, color: C.grey),
          const SizedBox(width: 6),
          Text(c.vehicle, style: ts(11, FontWeight.w600, C.grey)),
          const Spacer(),
          Text('${c.orders} طلبات النهاردة', style: ts(11, FontWeight.w700, C.ink)),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Text('متاح للطلبات', style: ts(11, FontWeight.w600, C.grey)),
          const Spacer(),
          Transform.scale(
            scale: 0.8,
            child: Switch(
              value: c.online,
              onChanged: (v) => admin.toggleCourier(c, v),
              activeTrackColor: const Color(0xFF1FA463),
              activeColor: Colors.white,
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: const Color(0xFFCBD3E1),
            ),
          ),
        ]),
        const Divider(height: 14, color: C.line),
        Row(children: [
          const Icon(Icons.person_outline, size: 14, color: C.grey),
          const SizedBox(width: 5),
          Expanded(
            child: Text('الدخول: ${c.username.isEmpty ? c.phone : c.username}',
                style: ts(10, FontWeight.w600, C.grey)),
          ),
          GestureDetector(
            onTap: () => _passwordDialog(c),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(color: C.blue.withOpacity(0.09), borderRadius: BorderRadius.circular(8)),
              child: Text('كلمة السر', style: ts(10.5, FontWeight.w800, C.blue)),
            ),
          ),
        ]),
        const SizedBox(height: 6),
        Text(
          assigned.isEmpty
              ? 'مفيش طلبات مسندة'
              : 'مسند له: ${assigned.map((o) => '#${o.no}').join(' · ')}',
          style: ts(10, FontWeight.w600, assigned.isEmpty ? C.grey : C.ink, h: 1.5),
        ),
      ]),
    );
  }

  Future<void> _passwordDialog(ACourier c) async {
    final pass = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('كلمة سر ${c.name}', style: ts(14, FontWeight.w800, C.ink)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('اسم الدخول: ${c.username.isEmpty ? c.phone : c.username}',
              style: ts(11.5, FontWeight.w600, C.grey)),
          const SizedBox(height: 12),
          TextField(
            controller: pass,
            obscureText: true,
            decoration: const InputDecoration(hintText: 'كلمة سر جديدة (٤ حروف على الأقل)'),
          ),
          const SizedBox(height: 8),
          Text('المندوب بيدخل بيها من صفحة /#/courier', style: ts(10, FontWeight.w500, C.grey)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('إلغاء', style: ts(12, FontWeight.w700, C.grey))),
          TextButton(
            onPressed: () async {
              final p = pass.text.trim();
              if (p.length < 4) return;
              final ok = await admin.setCourierPassword(c, p);
              if (!mounted) return;
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(ok ? 'كلمة سر ${c.name} اتحدثت' : 'مش قدرت أحفظ كلمة السر - السيرفر مش متاح',
                    style: ts(12, FontWeight.w700, Colors.white)),
                behavior: SnackBarBehavior.floating,
                backgroundColor: ok ? C.ink : C.red,
              ));
            },
            child: Text('حفظ', style: ts(12, FontWeight.w800, C.blue)),
          ),
        ],
      ),
    );
  }

  // ---------------------------------- مشتركات ----------------------------------

  Widget _pageHead(String title, String sub, {String? action, VoidCallback? onAction}) {
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: ts(20, FontWeight.w900, C.ink)),
          const SizedBox(height: 3),
          Text(sub, style: ts(12, FontWeight.w600, C.grey)),
        ]),
      ),
      if (action != null)
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onAction,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(color: C.blue, borderRadius: BorderRadius.circular(11)),
            child: Row(children: [
              const Icon(Icons.add, size: 16, color: Colors.white),
              const SizedBox(width: 6),
              Text(action, style: ts(12.5, FontWeight.w800, Colors.white)),
            ]),
          ),
        ),
    ]);
  }

  Widget _stat(String label, String value, Color color, IconData icon) {
    return Container(
      width: 190,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
      child: Row(children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(11)),
          child: Icon(icon, size: 19, color: color),
        ),
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: ts(17, FontWeight.w900, C.ink)),
          Text(label, style: ts(10.5, FontWeight.w600, C.grey)),
        ]),
      ]),
    );
  }

  Widget _panel({required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: ts(14, FontWeight.w800, C.ink)),
        const SizedBox(height: 10),
        child,
      ]),
    );
  }

  Widget _tableWrap(List<Widget> rows) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth < 820 ? 820.0 : c.maxWidth;
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(width: w, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows)),
      );
    });
  }

  Widget _headRow(List<String> cells, {List<int>? flexes}) {
    const defaultFlexes = [14, 20, 14, 12, 16, 24];
    final list = <Widget>[];
    for (int i = 0; i < cells.length; i++) {
      final int flex;
      if (flexes != null) {
        flex = i < flexes.length ? flexes[i] : 14;
      } else {
        flex = i < defaultFlexes.length ? defaultFlexes[i] : 14;
      }
      list.add(Expanded(flex: flex, child: Text(cells[i], style: ts(11, FontWeight.w800, C.grey))));
    }
    return Padding(padding: const EdgeInsets.only(bottom: 6), child: Row(children: list));
  }

  Widget _chip(String s) {
    final c = statusColor(s);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: c.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
      child: Text(s, style: ts(10.5, FontWeight.w800, c)),
    );
  }

  Widget _iconBtn(IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(color: color.withOpacity(0.09), borderRadius: BorderRadius.circular(9)),
        child: Icon(icon, size: 16, color: color),
      ),
    );
  }
}
