import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'data.dart';
import 'image_pick.dart';
import 'numbers.dart';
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
  String description;
  bool isActive;

  /// الـ uuid بتاع الصف في جدول `products`. ده المفتاح اللي بنعدّل ونمسح بيه،
  /// لأن المنتج اللي بيتضاف من الداشبورد مالوش `code`.
  String? rowId;
  AProduct({
    required this.id,
    required this.name,
    required this.cat,
    required this.img,
    required this.unit,
    required this.price,
    this.oldPrice,
    this.stock = true,
    this.description = '',
    this.isActive = true,
    this.rowId,
  });

  /// نسبة الخصم بتتحسب من السعرين. لو مفيش سعر قديم أو مش أكبر من الجديد، مفيش خصم.
  int get off => oldPrice == null || oldPrice == 0 || oldPrice! <= price
      ? 0
      : (((oldPrice! - price) / oldPrice!) * 100).round();
}

/// نسخة المعاينة بس (بتتبني بـ --dart-define): بتفتح اللوحة من غير تسجيل دخول
/// وبتضيف طلبات تجريبية فوق بيانات السيرفر عشان الشكل يبان. مش بتتطبق على النسخة الحقيقية.
const bool kPreviewAutoLogin = bool.fromEnvironment('PREVIEW_AUTOLOGIN');
const bool kDemoSales = bool.fromEnvironment('DEMO_SALES');

/// صنف داخل طلب: اسم المنتج والكمية وسعر الوحدة.
class AItem {
  final String name;
  final int qty;
  final int price;
  const AItem(this.name, this.qty, this.price);
}

/// يوم في رسم المبيعات.
class SalesDay {
  final String label;
  final int total;
  final bool today;
  const SalesDay(this.label, this.total, this.today);
}

/// منتج في قائمة الأكثر مبيعًا.
class TopProduct {
  final String name;
  final int qty;
  final int revenue;
  const TopProduct(this.name, this.qty, this.revenue);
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
  /// اسم منطقة التوصيل اللي اتسجلت على الطلب. فاضي لو الطلب جاله من نسخة
  /// قديمة من التطبيق مش بتختار منطقة، أو لو العميل اختار منطقة واتشالت.
  final String? zone;
  /// سعر التوصيل اللي اتسجل على الطلب فعلاً.
  final int deliveryFee;
  /// وقت الطلب الحقيقي من السيرفر، بيتستخدم في عمود "آخر طلب" في شاشة العملاء.
  final DateTime? at;
  /// أصناف الطلب — منها بتحسب شاشة المبيعات الأكثر مبيعًا.
  final List<AItem> lines;
  AOrder({
    required this.no,
    required this.customer,
    required this.phone,
    required this.time,
    required this.total,
    required this.items,
    required this.status,
    this.courier,
    this.zone,
    this.deliveryFee = 0,
    this.at,
    this.lines = const [],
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

/// منطقة توصيل وسعرها — بتتعدل من تاب «التوصيل» في الداشبورد.
class AZone {
  final String id;
  String name;
  int fee;
  int sort;
  bool active;
  AZone({
    this.id = '',
    required this.name,
    this.fee = 0,
    this.sort = 0,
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

  /// آخر محاولة لتغيير حالة طلب رفضها السيرفر — بتتعرض فوق جدول الطلبات.
  String? statusError;

  final List<AProduct> items = [];
  final List<Cat> categories = [];
  final List<AOrder> orders = [];
  final List<ACourier> couriers = [];
  final List<ACustomer> customers = [];
  final List<ACoupon> coupons = [];
  final List<AZone> zones = [];
  /// نسخة من طلبات الديمو، بتستخدم في نسخة المعاينة (DEMO_SALES) بس.
  List<AOrder> _seedOrders = const [];

  AdminState() {
    for (final p in products) {
      items.add(AProduct(id: p.id, name: p.name, cat: p.cat, img: p.img, unit: p.unit, price: p.price, oldPrice: p.oldPrice, stock: p.stock));
    }
    categories.addAll(cats);
    // طلبات تجريبية على آخر ٧ أيام: الرسم البياني والأكثر مبيعًا محتاجين تاريخ،
    // والطلبات دي بتتبني من غير سيرفر عشان الديمو يبان كامل.
    DateTime ago(int d, int h, int m) {
      final n = DateTime.now();
      return DateTime(n.year, n.month, n.day, h, m).subtract(Duration(days: d));
    }
    void demoOrder(int no, String cust, String phone, int total, String status, int d, int h, int m, List<AItem> lines) {
      final at = ago(d, h, m);
      orders.add(AOrder(
        no: no,
        customer: cust,
        phone: phone,
        time: _fmtTime(at),
        total: total,
        items: lines.fold<int>(0, (a, e) => a + e.qty),
        status: status,
        at: at,
        lines: lines,
      ));
    }
    demoOrder(10259, 'كريم حسن', '01206824928', 35, 'جديد', 0, 9, 4, const [AItem('عيش بلدي', 5, 7)]);
    demoOrder(10258, 'منى سعيد', '01001234567', 140, 'جاري التحضير', 0, 8, 40, const [AItem('لبن جهينة ١ لتر', 2, 38), AItem('بيض بلدي', 1, 64)]);
    demoOrder(10257, 'أحمد فتحي', '01112223334', 96, 'مع المندوب', 0, 8, 12, const [AItem('أرز مصري ١ كيلو', 1, 32), AItem('سكر ١ كيلو', 2, 32)]);
    demoOrder(10256, 'سارة إبراهيم', '01223334445', 210, 'في الطريق', 0, 7, 55, const [AItem('فراخ طازة ١ كيلو', 1, 120), AItem('لحمة كندوز ١ كيلو', 1, 90)]);
    demoOrder(10255, 'يوسف عادل', '01098887766', 78, 'تم التسليم', 1, 21, 30, const [AItem('جبنة بيضاء ٥٠٠ جرام', 1, 46), AItem('عيش فينو', 4, 8)]);
    demoOrder(10254, 'هالة محمود', '01115556677', 252, 'تم التسليم', 1, 20, 10, const [AItem('زيت عافية ١ لتر', 2, 62), AItem('أرز مصري ١ كيلو', 2, 32), AItem('سكر ١ كيلو', 2, 32)]);
    demoOrder(10253, 'محمد سيد', '01001112223', 140, 'تم التسليم', 2, 19, 20, const [AItem('لبن جهينة ١ لتر', 2, 38), AItem('بيض بلدي', 1, 64)]);
    demoOrder(10252, 'نورهان علي', '01277778888', 268, 'تم التسليم', 3, 18, 5, const [AItem('فراخ طازة ١ كيلو', 2, 120), AItem('عيش بلدي', 4, 7)]);
    demoOrder(10251, 'عمرو خالد', '01144445555', 96, 'تم التسليم', 3, 12, 40, const [AItem('سكر ١ كيلو', 3, 32)]);
    demoOrder(10250, 'دعاء مصطفى', '01066667777', 400, 'تم التسليم', 4, 17, 30, const [AItem('لحمة كندوز ١ كيلو', 2, 90), AItem('زيت عافية ١ لتر', 2, 62), AItem('أرز مصري ١ كيلو', 2, 32), AItem('عيش فينو', 4, 8)]);
    demoOrder(10249, 'إسلام رجب', '01233334444', 120, 'تم التسليم', 5, 16, 10, const [AItem('جبنة بيضاء ٥٠٠ جرام', 2, 46), AItem('عيش بلدي', 4, 7)]);
    demoOrder(10248, 'منال حسن', '01199990000', 380, 'تم التسليم', 6, 15, 0, const [AItem('فراخ طازة ١ كيلو', 2, 120), AItem('لبن جهينة ١ لتر', 2, 38), AItem('بيض بلدي', 1, 64)]);
    _seedOrders = List<AOrder>.from(orders);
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
    await loadVisits();
    if (kDemoSales) {
      const vals = [96, 121, 88, 143, 167, 132, 47];
      final days = last7;
      visitsTotal = 1268;
      visitsToday = vals.last;
      visitWeek = [for (var i = 0; i < days.length; i++) SalesDay(days[i].label, vals[i], days[i].today)];
    }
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
        ..addAll(catRows.map((c) => Cat(
              (c['name'] ?? '').toString(),
              (c['image'] ?? '').toString(),
              id: (c['id'] ?? '').toString(),
            )));

      items.clear();
      for (final p in proRows) {
        final rel = p['categories'];
        items.add(AProduct(
          rowId: (p['id'] ?? '').toString(),
          id: (p['code'] ?? '').toString(),
          name: (p['name'] ?? '').toString(),
          cat: rel is Map ? (rel['name'] ?? '').toString() : '',
          img: (p['image'] ?? '').toString(),
          unit: (p['unit'] ?? '').toString(),
          price: ((p['price'] as num?) ?? 0).round(),
          oldPrice: (p['old_price'] as num?)?.round(),
          stock: ((p['stock'] as num?) ?? 0) > 0,
          description: (p['description'] ?? '').toString(),
          isActive: p['is_active'] == true,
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
        final lines = <AItem>[];
        for (final e in its) {
          final m = e as Map;
          lines.add(AItem(
            (m['product_name'] ?? '').toString(),
            (((m['quantity'] as num?) ?? 0)).toInt(),
            ((m['unit_price'] as num?) ?? 0).round(),
          ));
        }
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
          zone: (o['delivery_zone'] ?? '').toString(),
          deliveryFee: ((o['delivery_fee'] as num?) ?? 0).round(),
          at: created,
          lines: lines,
        ));
      }
      // نسخة المعاينة بس: طلبات الديمو بتتضاف فوق بيانات السيرفر عشان الشكل يبان.
      if (kDemoSales) orders.addAll(_seedOrders);
      // عدد طلبات كل مندوب النهاردة بيتحسب من الطلبات نفسها،
      // مش رقم ثابت — قبل كده كان دايمًا ٠.
      for (final c in couriers) {
        c.orders = orders.where((o) => o.courier == c.name && _isToday(o)).length;
      }
      // مناطق التوصيل
      final zoneRows = (d['zones'] as List?) ?? const [];
      zones
        ..clear()
        ..addAll(zoneRows.map((z) {
          final m = z as Map<String, dynamic>;
          return AZone(
            id: (m['id'] ?? '').toString(),
            name: (m['name'] ?? '').toString(),
            fee: ((m['fee'] as num?) ?? 0).round(),
            sort: ((m['sort_order'] as num?) ?? 0).toInt(),
            active: m['active'] != false,
          );
        }));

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
    adminSessionExpired = false;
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

  // ---------------------------- أرقام شاشة المبيعات ----------------------------

  /// إجمالي المبيعات من كل الطلبات اللي على اللوحة.
  int get totalRevenue => orders.fold(0, (a, o) => a + o.total);

  /// عدد الطلبات اللي دخلت في الحساب.
  int get ordersCount => orders.length;

  /// متوسط قيمة الطلب.
  int get avgOrder => orders.isEmpty ? 0 : (totalRevenue / orders.length).round();

  /// إجمالي مبيعات كل يوم من آخر ٧ أيام، الأقدم الأول.
  List<SalesDay> get last7 {
    const arDays = ['الأحد', 'الاتنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final out = <SalesDay>[];
    for (var i = 6; i >= 0; i--) {
      final d = today.subtract(Duration(days: i));
      final total = orders.where((o) {
        final at = o.at;
        if (at == null) return i == 0; // طلب من غير تاريخ = النهاردة
        final l = at.toLocal();
        return l.year == d.year && l.month == d.month && l.day == d.day;
      }).fold<int>(0, (a, o) => a + o.total);
      out.add(SalesDay(arDays[d.weekday % 7], total, i == 0));
    }
    return out;
  }

  // ------------------------------ الزيارات ------------------------------

  int visitsToday = 0;
  int visitsTotal = 0;
  List<SalesDay> visitWeek = const [];

  static const _arDays = ['الأحد', 'الاتنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];

  /// بيقرأ عدّاد الزيارات من السيرفر.
  Future<void> loadVisits() async {
    final vs = await remote.visitStats();
    if (vs == null) return;
    visitsToday = ((vs['today'] as num?) ?? 0).toInt();
    visitsTotal = ((vs['total'] as num?) ?? 0).toInt();
    final rows = (vs['days'] as List?) ?? const [];
    final list = <SalesDay>[];
    for (final r in rows) {
      final m = r as Map;
      final ds = (m['d'] ?? '').toString();
      final dt = DateTime.tryParse(ds);
      list.add(SalesDay(dt == null ? ds : _arDays[dt.weekday % 7], ((m['c'] as num?) ?? 0).toInt(), false));
    }
    if (list.isNotEmpty) {
      final last = list.last;
      list[list.length - 1] = SalesDay(last.label, last.total, true);
    }
    visitWeek = list;
    notifyListeners();
  }

  /// أكتر ٥ منتجات مبيعًا بالكمية، ومنهم إيراد كل منتج.
  List<TopProduct> get topProducts {
    final m = <String, TopProduct>{};
    for (final o in orders) {
      for (final it in o.lines) {
        if (it.name.isEmpty) continue;
        final cur = m[it.name];
        m[it.name] = TopProduct(
          it.name,
          (cur?.qty ?? 0) + it.qty,
          (cur?.revenue ?? 0) + it.qty * it.price,
        );
      }
    }
    final list = m.values.toList()..sort((a, b) => b.qty.compareTo(a.qty));
    return list.take(5).toList();
  }

  /// التعديل مقفول طول ما السيرفر مش راد: الشاشة ساعتها بتعرض بيانات وهمية،
  /// وأي تغيير فيها بيضيع، فبنمنعه بدل ما اللي شغال عليها يفتكر إنه عدل حاجة حقيقية.
  bool get canEdit => live;

  /// التوصيل مش محسوب على الطلب؟ بيحصل لما الطلب ييجي من نسخة قديمة من
  /// التطبيق مش بتبعت منطقة، أو لما المنطقة اللي اتسجلت سعرها في الإعدادات
  /// أكبر من صفر والطلب اتكتب بتوصيل صفر. المنطقة اللي سعرها صفر فعلاً في
  /// الإعدادات مش بتتعلم كإنها ناقصة.
  bool feeMissing(AOrder o) {
    final z = (o.zone ?? '').trim();
    if (z.isEmpty) return true;
    if (o.deliveryFee > 0) return false;
    final cfg = zones.where((e) => e.name == z).toList();
    return cfg.isEmpty || cfg.first.fee > 0;
  }

  /// عدد الطلبات اللي التوصيل مش محسوب عليها.
  int get missingFeeCount => orders.where(feeMissing).length;

  void setStatus(AOrder o, String s) {
    if (!live) return;
    final prev = o.status;
    o.status = s;
    statusError = null;
    notifyListeners();
    // الكتابة بتروح للسيرفر مباشرة، مش من خلال ordersApi، عشان مسار الكتابة
    // ما يبقاش مربوط بقراءة الكتالوج. ولو السيرفر رفض، الشيب بترجع لحالتها
    // القديمة وبنقول للمستخدم إنها مااتحفظتش.
    unawaited(_saveStatus(o, prev, s));
  }

  Future<void> _saveStatus(AOrder o, String prev, String s) async {
    final err = await remote.setStatus(o.no, s);
    if (err == null) {
      statusError = null;
    } else {
      o.status = prev;
      statusError = 'حالة الطلب #${o.no} مااتحفظتش على السيرفر: ${_statusErrorText(err)}';
    }
    notifyListeners();
  }

  String _statusErrorText(String err) {
    switch (err) {
      case 'session_expired':
        return 'الجلسة انتهت — سجّل دخول تاني';
      case 'not_admin':
        return 'مش مسجّل دخول بحساب صاحب المتجر';
      case 'bad_status':
      case 'unknown_status':
        return 'الحالة دي مش معروفة للسيرفر';
      case 'no_order':
        return 'الطلب مش موجود في قاعدة البيانات';
      case 'no_response':
        return 'السيرفر مردّش';
      default:
        return err;
    }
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
  Future<CourierDeleteResult> deleteCourier(ACourier c) async {
        if (!live || c.id.isEmpty) {
                return const CourierDeleteResult(CourierDeleteStatus.failed, error: 'السيرفر مش متاح لحذف المندوب.');
        }
        final result = await remote.deleteCourierRow(c.id);
        if (result.status == CourierDeleteStatus.deleted) {
                couriers.removeWhere((item) => item.id == c.id);
                notifyListeners();
        }
        return result;
  }
  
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

  /// كود منتج جديد. كل صف لازم يبقى له code: التطبيق بيربط المنتج بالـ code
  /// (`_uuidByCode`) والسلة بتبعته في الطلب — من غيره الصنف مايتطلبش أصلاً.
  String newProductCode() {
    final ms = DateTime.now().millisecondsSinceEpoch;
    final rnd = math.Random().nextInt(0x10000).toRadixString(16).padLeft(4, '0');
    return 'p$ms$rnd';
  }

  /// رسالة عربية واضحة لأي فشل في كتابة المنتجات — بدل ما الفورم يسكت.
  String productWriteError(String? raw) {
    if (raw == null || raw.isEmpty) return 'مش قادر أوصل للسيرفر — جرّب تاني';
    if (raw == 'session_expired') return 'جلسة الدخول انتهت — سجّل دخول تاني وكرّر';
    if (raw == 'no_row') return 'الصنف مش موجود في قاعدة البيانات (اتمسح أو الكود اتغير) — اعمل تحديث للصفحة وجرّب تاني';
    if (raw.contains('23505') || raw.contains('duplicate key')) return 'فيه منتج بنفس الكود — جرّب تاني';
    if (raw.contains('42501') || raw.contains('permission denied') || raw.contains(' 401') || raw.contains(' 403')) {
      return 'السيرفر رفض العملية (صلاحيات) — اتأكد إنك داخل بحساب المالك';
    }
    return 'العملية فشلت على السيرفر: $raw';
  }

  /// بيرجع نص الخطأ، أو null لو الحفظ نجح. الجديد بياخد code متولّد،
  /// والتعديل بيمسك على الـ uuid بتاع الصف.
  Future<String?> saveProduct(AProduct p, {bool isNew = false}) async {
    if (!live) {
      if (isNew) items.insert(0, p);
      notifyListeners();
      return null;
    }
    String? categoryId;
    for (final category in categories) {
      if (category.name == p.cat) {
        categoryId = category.id;
        break;
      }
    }
    if (categoryId == null || categoryId.isEmpty) {
      return 'اختار قسم موجود قبل ما تحفظ المنتج';
    }
    final row = <String, dynamic>{
      'name': p.name,
      'category_id': categoryId,
      'price': p.price,
      'old_price': p.oldPrice,
      'unit': p.unit,
      'description': p.description,
      'image': p.img,
      'stock': p.stock ? 25 : 0,
      'is_active': p.isActive,
    };
    if (isNew) row['code'] = newProductCode();
    final ok = await remote.saveProductRow(
      rowId: isNew ? null : p.rowId,
      code: isNew ? null : p.id,
      row: row,
    );
    if (!ok) return productWriteError(remote.lastError);
    // بنقرا من السيرفر تاني عشان الصف الجديد ياخد الـ uuid والـ code الحقيقيين،
    // وعشان اللي على الشاشة يبقى نفس اللي في قاعدة البيانات.
    await loadServer();
    notifyListeners();
    return null;
  }

  /// بيرجع نص الخطأ، أو null لو المسح نجح فعلاً في قاعدة البيانات.
  Future<String?> deleteProduct(AProduct p) async {
    if (!live) {
      items.remove(p);
      notifyListeners();
      return null;
    }
    final ok = await remote.deleteProductRow(rowId: p.rowId, code: p.id);
    if (!ok) return productWriteError(remote.lastError);
    items.remove(p);
    notifyListeners();
    return null;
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

  /// إضافة قسم جديد. بترجع true بس لو السيرفر قبل الحفظ، عشان الشاشة
  /// تقول لصاحب المتجر لو الحفظ فشل بدل ما القسم يختفي بعد التحديث.
  Future<bool> addCategory(String name, String img) async {
    if (!live) return false;
    final id = await remote.addCategoryRow(name, img);
    if (id == null) return false;
    categories.add(Cat(name, img, id: id));
    notifyListeners();
    return true;
  }

  void deleteCategory(Cat c) {
    if (!live) return;
    categories.remove(c);
    if (live) remote.deleteCategoryRow(c.name);
    notifyListeners();
  }

  int countOf(String cat) => items.where((p) => p.cat == cat).length;

  /// حفظ منطقة (جديدة أو تعديل سعرها). بيرجع نص الخطأ أو null.
  Future<String?> saveZone(AZone z) async {
    if (!live) return 'السيرفر مش راد، التعديل متوقف دلوقتي';
    final name = z.name.trim();
    if (name.isEmpty) return 'اكتب اسم المنطقة';
    if (z.fee < 0) return 'السعر ماينفعش يكون أقل من صفر';
    final row = <String, dynamic>{
      'name': name,
      'fee': z.fee,
      'sort_order': z.sort,
      'active': z.active,
    };
    final ok = await remote.saveZoneRow(id: z.id.isEmpty ? null : z.id, row: row);
    if (!ok) return remote.adminWriteError();
    await loadServer();
    return null;
  }

  Future<void> deleteZone(AZone z) async {
    if (!live || z.id.isEmpty) return;
    zones.remove(z);
    notifyListeners();
    await remote.deleteZoneRow(z.id);
    await loadServer();
  }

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
      builder: (context, _) => (admin.logged || kPreviewAutoLogin) ? const AdminHome() : const AdminLogin(),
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
                  _input(email, 'info@hyperhome-eg.com', false),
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
  final Set<String> _deletingCouriers = {};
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
  static const names = ['المبيعات', 'الطلبات', 'المنتجات', 'الأقسام', 'التوصيل', 'المناديب', 'العملاء', 'الكوبونات'];
  static const icons = [Icons.insights_outlined, Icons.receipt_long_outlined, Icons.inventory_2_outlined, Icons.category_outlined, Icons.local_shipping_outlined, Icons.delivery_dining_outlined, Icons.people_outline, Icons.local_offer_outlined];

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
      case 0:
        return _salesPage();
      case 2:
        return _productsPage();
      case 3:
        return _catsPage();
      case 4:
        return _zonesPage();
      case 5:
        return _couriersPage();
      case 6:
        return _customersPage();
      case 7:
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
          if (names[i] == 'الطلبات')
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

  // ---------------------------------- المبيعات ----------------------------------

  Widget _salesPage() {
    final days = admin.last7;
    final top = admin.topProducts;
    final noOrders = admin.ordersCount == 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _pageHead('المبيعات', 'مبيعات المحل من الطلبات اللي على اللوحة'),
      if (kDemoSales) ...[
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: C.yellow.withOpacity(0.22),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: C.yellow),
          ),
          child: Row(children: [
            const Icon(Icons.science_outlined, size: 16, color: C.ink),
            const SizedBox(width: 8),
            Expanded(
              child: Text('نسخة معاينة: الأرقام دي تجريبية للعرض، مش مبيعات حقيقية',
                  style: ts(11.5, FontWeight.w700, C.ink)),
            ),
          ]),
        ),
      ],
      const SizedBox(height: 16),
      LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth >= 430 ? 190.0 : (c.maxWidth - 12) / 2;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          _stat('مبيعات النهاردة', money(admin.todayRevenue), const Color(0xFF1E9E5A), Icons.payments_outlined, width: w),
          _stat('إجمالي المبيعات', money(admin.totalRevenue), C.blue, Icons.account_balance_wallet_outlined, width: w),
          _stat('عدد الطلبات', '${admin.ordersCount}', const Color(0xFFB8791A), Icons.receipt_long_outlined, width: w),
          _stat('متوسط الطلب', money(admin.avgOrder), const Color(0xFF7A3FB8), Icons.show_chart, width: w),
        ]);
      }),
      const SizedBox(height: 16),
      _panel(
        title: 'مبيعات آخر ٧ أيام',
        child: noOrders ? _salesEmpty() : _salesChart(days),
      ),
      const SizedBox(height: 16),
      _panel(
        title: 'الأكثر مبيعًا',
        child: top.isEmpty ? _salesEmpty() : _topList(top),
      ),
      const SizedBox(height: 16),
      _panel(
        title: 'الزيارات',
        child: Column(children: [
          Row(children: [
            _miniStat('زيارات النهاردة', '${admin.visitsToday}'),
            _miniStat('إجمالي الزيارات', '${admin.visitsTotal}'),
            _miniStat('آخر ٧ أيام', '${admin.visitWeek.fold<int>(0, (a, d) => a + d.total)}'),
          ]),
          const SizedBox(height: 16),
          if (admin.visitWeek.isEmpty)
            _salesEmpty()
          else
            _salesChart(admin.visitWeek, color: const Color(0xFF0E8C8C)),
        ]),
      ),
    ]);
  }

  Widget _miniStat(String label, String value) {
    return Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: ts(17, FontWeight.w900, C.ink)),
        const SizedBox(height: 2),
        Text(label, style: ts(10.5, FontWeight.w600, C.grey)),
      ]),
    );
  }

  Widget _salesEmpty() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 26),
      alignment: Alignment.center,
      child: Column(children: [
        const Icon(Icons.bar_chart_rounded, size: 30, color: C.grey),
        const SizedBox(height: 8),
        Text('لسه مفيش طلبات مسجلة', style: ts(13, FontWeight.w800, C.ink)),
        const SizedBox(height: 4),
        Text('أول ما الطلبات تيجي، الأرقام والرسم البياني هيظهروا هنا.',
            textAlign: TextAlign.center, style: ts(11.5, FontWeight.w600, C.grey)),
      ]),
    );
  }

  Widget _salesChart(List<SalesDay> days, {Color? color}) {
    final base = color ?? C.blue;
    final peak = days.fold<int>(1, (a, d) => d.total > a ? d.total : a);
    return SizedBox(
      height: 190,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final d in days)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Text(d.total == 0 ? '—' : '${d.total}',
                    style: ts(10.5, FontWeight.w800, d.today ? base : C.grey)),
                const SizedBox(height: 6),
                Container(
                  height: 16 + (110 * d.total / peak),
                  decoration: BoxDecoration(
                    color: d.today ? base : base.withOpacity(0.30),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(9)),
                  ),
                ),
                const SizedBox(height: 8),
                Text(d.label, style: ts(10.5, FontWeight.w700, d.today ? base : C.grey)),
              ]),
            ),
          ),
      ]),
    );
  }

  Widget _topList(List<TopProduct> top) {
    final maxQty = top.first.qty == 0 ? 1 : top.first.qty;
    return Column(children: [
      for (var i = 0; i < top.length; i++)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
          child: Row(children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: i == 0 ? C.blue : C.blue.withOpacity(0.10),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('${i + 1}', style: ts(11, FontWeight.w900, i == 0 ? Colors.white : C.blue)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(top[i].name, style: ts(12.5, FontWeight.w800, C.ink)),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: top[i].qty / maxQty,
                    minHeight: 7,
                    backgroundColor: C.line,
                    valueColor: AlwaysStoppedAnimation<Color>(i == 0 ? C.blue : C.blue.withOpacity(0.45)),
                  ),
                ),
              ]),
            ),
            const SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${top[i].qty} قطعة', style: ts(11.5, FontWeight.w800, C.ink)),
              Text(money(top[i].revenue), style: ts(10.5, FontWeight.w600, C.grey)),
            ]),
          ]),
        ),
    ]);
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
        if (admin.missingFeeCount > 0)
          _stat('توصيل غير محسوب', '${admin.missingFeeCount}', C.red, Icons.error_outline),
      ]),
      const SizedBox(height: 16),
      if (admin.statusError != null) ...[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFFDECEC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFF3C2C2)),
          ),
          child: Row(children: [
            const Icon(Icons.error_outline, size: 15, color: C.red),
            const SizedBox(width: 6),
            Expanded(child: Text(admin.statusError!, style: ts(11.5, FontWeight.w700, C.red))),
          ]),
        ),
        const SizedBox(height: 12),
      ],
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
        Expanded(flex: 12, child: Text('\u2066#${o.no}\u2069', style: ts(12.5, FontWeight.w800, C.ink))),
        Expanded(
          flex: 18,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(o.customer, style: ts(12.5, FontWeight.w700, C.ink)),
            Wrap(spacing: 6, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text('${o.items} أصناف · ${o.phone}', style: ts(10.5, FontWeight.w500, C.grey)),
              if (admin.feeMissing(o)) _feeWarn(),
            ]),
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
          title: Text('طلب \u2066#${o.no}\u2069', style: ts(16, FontWeight.w900, C.ink)),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${o.customer} · ${o.phone}', style: ts(12.5, FontWeight.w600, C.grey)),
                const SizedBox(height: 4),
                Text('${o.items} أصناف · ${money(o.total)} · ${o.time}', style: ts(12, FontWeight.w600, C.grey)),
                if (admin.feeMissing(o)) ...[
                  const SizedBox(height: 10),
                  _feeWarn(big: true),
                  const SizedBox(height: 6),
                  Text('الطلب ده اتسجل من غير سعر توصيل، فمتحصّلش من العميل. حصّله بنفسك أو ضيفه على الفاتورة.',
                      style: ts(11, FontWeight.w600, C.grey)),
                ],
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

  /// علامة حمرا واضحة على أي طلب التوصيل مش محسوب عليه.
  Widget _feeWarn({bool big = false}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: big ? 10 : 7, vertical: big ? 6 : 3),
      decoration: BoxDecoration(
        color: const Color(0xFFFDECEC),
        borderRadius: BorderRadius.circular(big ? 9 : 7),
        border: Border.all(color: const Color(0xFFF3C2C2)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.error_outline, size: big ? 14 : 11, color: C.red),
        const SizedBox(width: 4),
        Text('توصيل غير محسوب', style: ts(big ? 11.5 : 9.5, FontWeight.w800, C.red)),
      ]),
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
            _iconBtn(Icons.delete_outline, C.red, () async {
              final e = await admin.deleteProduct(p);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(e ?? 'اتمسح «${p.name}» من قاعدة البيانات'),
                backgroundColor: e == null ? const Color(0xFF1E9E5A) : C.red,
                behavior: SnackBarBehavior.floating,
              ));
            }),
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
    final img = TextEditingController(text: p?.img ?? '');
    var cat = p?.cat ?? presetCat ?? (admin.categories.isEmpty ? 'خضار وفاكهة' : admin.categories.first.name);
    var stock = p?.stock ?? true;
    var uploading = false;
    var saving = false;
    String? uploadErr;
    String? err;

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
                _formField('رابط الصورة (أو مسار أصل)', img, hint: 'ارفع صورة من الجهاز أو الصق رابط'),
                const SizedBox(height: 8),
                Row(children: [
                  GestureDetector(
                    onTap: () async {
                      if (uploading) return;
                      setLocal(() => uploadErr = null);
                      PickOutcome out;
                      try {
                        out = await pickImageFile();
                      } catch (e) {
                        if (!mounted) return;
                        setLocal(() => uploadErr = 'مقدرتش أفتح صور الجهاز: $e');
                        return;
                      }
                      if (out.cancelled) return;
                      final picked = out.image;
                      if (picked == null) {
                        if (!mounted) return;
                        setLocal(() => uploadErr = out.error ?? 'مقدرتش أقرا الصورة، جرب تاني');
                        return;
                      }
                      if (!mounted) return;
                      setLocal(() => uploading = true);
                      final url = await remote.uploadProductImage(picked.bytes, picked.name);
                      if (!mounted) return;
                      setLocal(() => uploading = false);
                      if (url == null) {
                        setLocal(() => uploadErr = 'الرفع فشل: ${remote.uploadError()}');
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
                if (err != null) ...[
                  const SizedBox(height: 10),
                  Text(err!, style: ts(11, FontWeight.w700, C.red)),
                ],
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () async {
                        if (saving) return;
                        final nm = name.text.trim();
                        final pr = parseIntLoose(price.text);
                        final oldText = oldP.text.trim();
                        final oldRaw = oldText.isEmpty ? null : parseIntLoose(oldText);
                        if (nm.isEmpty) {
                          setLocal(() => err = 'اكتب اسم المنتج');
                          return;
                        }
                        if (pr == null) {
                          setLocal(() => err = 'السعر لازم يكون رقم — اكتب 25 أو ٢٥');
                          return;
                        }
                        if (pr <= 0) {
                          setLocal(() => err = 'السعر لازم يكون أكبر من صفر');
                          return;
                        }
                        if (oldText.isNotEmpty && oldRaw == null) {
                          setLocal(() => err = 'السعر قبل الخصم لازم يكون رقم — أو سيبه فاضي');
                          return;
                        }
                        if (oldRaw != null && oldRaw <= pr) {
                          setLocal(() => err = 'السعر قبل الخصم لازم يكون أكبر من سعر البيع');
                          return;
                        }
                        setLocal(() => err = null);
                        final old = oldRaw;
                        setLocal(() => saving = true);
                        String? werr;
                        if (isNew) {
                          werr = await admin.saveProduct(
                            AProduct(
                              id: '',
                              name: nm,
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
                          p.name = nm;
                          p.price = pr;
                          p.oldPrice = old;
                          p.cat = cat;
                          p.unit = unit.text.trim();
                          p.img = img.text.trim();
                          p.stock = stock;
                          werr = await admin.saveProduct(p);
                        }
                        if (!mounted) return;
                        setLocal(() => saving = false);
                        if (werr != null) {
                          // الفورم بيفضل مفتوح بالبيانات زي ما هي عشان مايخسرهاش
                          setLocal(() => err = werr);
                          return;
                        }
                        Navigator.of(ctx).pop();
                      },
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(color: C.blue, borderRadius: BorderRadius.circular(11)),
                        child: Center(
                            child: Text(saving ? 'بيحفظ...' : (isNew ? 'إضافة المنتج' : 'حفظ التعديل'),
                                style: ts(13, FontWeight.w800, Colors.white))),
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
                _headRow(['الموبايل', 'الاسم', 'تاريخ التسجيل', 'الطلبات', 'آخر طلب', 'إجراءات'],
                    flexes: [22, 26, 18, 10, 16, 22]),
                for (final c in admin.customers) _customerRow(c),
              ]),
      ),
    ]);
  }

  Widget _customerRow(ACustomer c) {
    final d = c.createdAt.toLocal();
    final date = '${d.day}/${d.month}/${d.year}';
    // عدد طلبات العميل وآخر طلب بيتحسبوا من الطلبات المحمّلة، مطابقةً برقم الموبايل.
    final mine = admin.orders.where((o) => o.phone == c.phone).toList();
    DateTime? lastAt;
    for (final o in mine) {
      final t = o.at;
      if (t != null && (lastAt == null || t.isAfter(lastAt))) lastAt = t;
    }
    final lastTxt = lastAt == null
        ? '—'
        : '${lastAt.toLocal().day}/${lastAt.toLocal().month}/${lastAt.toLocal().year}';
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.line))),
      child: Row(children: [
        Expanded(flex: 22, child: Text(c.phone, style: ts(12.5, FontWeight.w800, C.ink))),
        Expanded(flex: 26, child: Text(c.name.isEmpty ? '—' : c.name, style: ts(12, FontWeight.w600, C.ink))),
        Expanded(flex: 18, child: Text(date, style: ts(11.5, FontWeight.w600, C.grey))),
        Expanded(
          flex: 10,
          child: Text('${mine.length}', style: ts(12.5, FontWeight.w800, mine.isEmpty ? C.grey : C.blue)),
        ),
        Expanded(flex: 16, child: Text(lastTxt, style: ts(11.5, FontWeight.w600, C.grey))),
        Expanded(
          flex: 22,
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
                        final codeText = code.text.trim().toUpperCase();
                        final val = parseIntLoose(value.text);
                        final minText = minOrder.text.trim();
                        final minVal = minText.isEmpty ? 0 : parseIntLoose(minText);
                        final limitText = limit.text.trim();
                        final limitVal = limitText.isEmpty ? null : parseIntLoose(limitText);
                        if (codeText.length < 2) {
                          setLocal(() => err = 'اكتب كود الخصم (حرفين على الأقل)');
                          return;
                        }
                        if (val == null) {
                          setLocal(() => err = kind == 'percent'
                              ? 'اكتب نسبة الخصم بالأرقام — مثال: 10 أو ١٠'
                              : 'اكتب قيمة الخصم بالأرقام — مثال: 25 أو ٢٥');
                          return;
                        }
                        if (val <= 0) {
                          setLocal(() => err = 'قيمة الخصم لازم تكون أكبر من صفر');
                          return;
                        }
                        if (kind == 'percent' && val > 100) {
                          setLocal(() => err = 'النسبة لازم تكون 100% أو أقل');
                          return;
                        }
                        if (minVal == null) {
                          setLocal(() => err = 'أقل قيمة طلب لازم تكون رقم — أو سيبها فاضية');
                          return;
                        }
                        if (limitText.isNotEmpty && limitVal == null) {
                          setLocal(() => err = 'أقصى عدد استخدامات لازم يكون رقم — أو سيبه فاضي');
                          return;
                        }
                        if (limitVal != null && limitVal <= 0) {
                          setLocal(() => err = 'أقصى عدد استخدامات لازم يكون أكبر من صفر');
                          return;
                        }
                        final cc = ACoupon(
                          id: c?.id ?? '',
                          code: codeText,
                          kind: kind,
                          value: val,
                          minOrder: minVal,
                          expiresAt: c?.expiresAt,
                          usageLimit: limitVal,
                          usedCount: c?.usedCount ?? 0,
                          active: active,
                        );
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

  Widget _formField(String label, TextEditingController c, {bool number = false, String? hint}) {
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
            decoration: InputDecoration(
              border: InputBorder.none,
              isDense: true,
              hintText: hint,
              hintStyle: ts(11.5, FontWeight.w600, C.grey),
            ),
          ),
        ),
      ),
    ]);
  }

  // ---------------------------------- التوصيل ----------------------------------

  Widget _zonesPage() {
    final active = admin.zones.where((z) => z.active).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _pageHead('التوصيل', '${admin.zones.length} منطقة · $active شغالة · السعر بيتحسب على الطلب',
          action: 'منطقة جديدة', onAction: _zoneDialog),
      const SizedBox(height: 16),
      _panel(
        title: 'مناطق التوصيل وسعرها',
        child: admin.zones.isEmpty
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text('مفيش مناطق توصيل لسه. ضيف أول منطقة وسعرها.',
                    style: ts(12, FontWeight.w600, C.grey)),
              )
            : _tableWrap([
                _headRow(['المنطقة', 'سعر التوصيل', 'الحالة', 'إجراءات'], flexes: [32, 22, 18, 18]),
                for (final z in admin.zones) _zoneRow(z),
              ]),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
        child: Row(children: [
          const Icon(Icons.info_outline, size: 18, color: C.blue),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'العميل بيختار منطقته في السلة، وسعرها بيتضاف على إجمالي الطلب قبل ما يكمّل. '
              'الطلب مايتعملش من غير ما يختار منطقة، والسعر بيتحسب على السيرفر من الجدول ده — مش من التطبيق.',
              style: ts(11.5, FontWeight.w600, C.ink, h: 1.7),
            ),
          ),
        ]),
      ),
    ]);
  }

  Widget _zoneRow(AZone z) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.line))),
      child: Row(children: [
        Expanded(flex: 32, child: Text(z.name, style: ts(12.5, FontWeight.w900, C.ink))),
        Expanded(flex: 22, child: Text('${z.fee} ج.م', style: ts(12.5, FontWeight.w800, C.blue))),
        Expanded(
          flex: 18,
          child: Text(z.active ? 'شغالة' : 'موقوفة',
              style: ts(11, FontWeight.w800, z.active ? const Color(0xFF1E9E5A) : C.grey)),
        ),
        Expanded(
          flex: 18,
          child: Row(children: [
            _iconBtn(Icons.edit_outlined, C.blue, () => _zoneDialog(z: z)),
            const SizedBox(width: 8),
            _iconBtn(Icons.delete_outline, C.red, () => _zoneDelete(z)),
          ]),
        ),
      ]),
    );
  }

  /// تأكيد الحذف: المنطقة بتتشال من الاختيار للعملاء الجداد، والطلبات القديمة
  /// بتفضل زي ما هي (اسمها وسعرها متسجلين على الطلب نفسه).
  Future<void> _zoneDelete(AZone z) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('حذف منطقة ${z.name}؟', style: ts(15, FontWeight.w900, C.ink)),
        content: Text('المنطقة هتتشال من السلة، ومحدش هيقدر يطلب عليها تاني. الطلبات القديمة مش هتتغير.',
            style: ts(12, FontWeight.w600, C.grey, h: 1.7)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('إلغاء', style: ts(12.5, FontWeight.w700, C.grey))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text('احذف', style: ts(12.5, FontWeight.w800, C.red))),
        ],
      ),
    );
    if (ok == true) {
      await admin.deleteZone(z);
      if (mounted) setState(() {});
    }
  }

  Future<void> _zoneDialog({AZone? z}) async {
    final isNew = z == null;
    final name = TextEditingController(text: z?.name ?? '');
    final fee = TextEditingController(text: z == null ? '' : '${z.fee}');
    var active = z?.active ?? true;
    var saving = false;
    String? err;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Container(
            width: 420,
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(isNew ? 'منطقة توصيل جديدة' : 'تعديل ${z.name}', style: ts(16, FontWeight.w900, C.ink)),
                const SizedBox(height: 4),
                Text('الاسم زي ما العميل هيشوفه في السلة، والسعر بالجنيه.',
                    style: ts(11, FontWeight.w600, C.grey)),
                const SizedBox(height: 16),
                _formField('اسم المنطقة', name, hint: 'مثال: ببا'),
                const SizedBox(height: 12),
                _formField('سعر التوصيل (ج.م)', fee, number: true, hint: 'مثال: 15'),
                const SizedBox(height: 12),
                Row(children: [
                  Transform.scale(scale: 0.8, child: Switch(value: active, onChanged: (v) => setLocal(() => active = v))),
                  Text(active ? 'شغالة — بتظهر للعملاء' : 'موقوفة — مش بتظهر',
                      style: ts(11.5, FontWeight.w700, active ? const Color(0xFF1E9E5A) : C.grey)),
                ]),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!, style: ts(11, FontWeight.w700, C.red)),
                ],
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: saving
                          ? null
                          : () async {
                              final n = name.text.trim();
                              final f = parseIntLoose(fee.text);
                              if (n.isEmpty) {
                                setLocal(() => err = 'اكتب اسم المنطقة');
                                return;
                              }
                              if (f == null) {
                                setLocal(() => err = 'اكتب سعر التوصيل بالأرقام — مثال: 15 أو ١٥');
                                return;
                              }
                              if (f < 0) {
                                setLocal(() => err = 'سعر التوصيل ماينفعش يكون أقل من صفر');
                                return;
                              }
                              setLocal(() {
                                saving = true;
                                err = null;
                              });
                              final e = await admin.saveZone(AZone(
                                id: z?.id ?? '',
                                name: n,
                                fee: f,
                                sort: z?.sort ?? (admin.zones.length + 1),
                                active: active,
                              ));
                              if (!ctx.mounted) return;
                              setLocal(() => saving = false);
                              if (e != null) {
                                setLocal(() => err = e);
                                return;
                              }
                              Navigator.of(ctx).pop();
                              if (mounted) setState(() {});
                            },
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: saving ? C.grey : C.blue,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Center(
                          child: Text(saving ? 'بيتحفظ...' : (isNew ? 'إضافة المنطقة' : 'حفظ التعديل'),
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
    // خانة الصورة بتبدأ فاضية: مفيش صورة افتراضية تتحسب على القسم بالغلط،
    // وصاحب المتجر يشوف بنفسه إن الرفع ماحصلش.
    final img = TextEditingController();
    var uploading = false;
    var saving = false;
    String? uploadErr;
    String? saveErr;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          void safeSet(VoidCallback fn) {
            try {
              setLocal(fn);
            } catch (_) {}
          }

          Future<void> pickAndUpload() async {
            if (uploading) return;
            safeSet(() {
              uploadErr = null;
              saveErr = null;
            });
            PickOutcome out;
            try {
              out = await pickImageFile();
            } catch (e) {
              safeSet(() => uploadErr = 'مقدرتش أفتح صور الجهاز: $e');
              return;
            }
            if (out.cancelled) return;
            final picked = out.image;
            if (picked == null) {
              safeSet(() => uploadErr = out.error ?? 'مقدرتش أقرا الصورة، جرب تاني');
              return;
            }
            safeSet(() => uploading = true);
            final url = await remote.uploadProductImage(picked.bytes, picked.name);
            safeSet(() => uploading = false);
            if (url == null) {
              safeSet(() => uploadErr = 'الرفع فشل: ${remote.uploadError()}');
              return;
            }
            img.text = url;
            safeSet(() => uploadErr = null);
          }

          Future<void> save() async {
            if (saving) return;
            final n = name.text.trim();
            if (n.isEmpty) {
              safeSet(() => saveErr = 'اكتب اسم القسم الأول');
              return;
            }
            if (uploading) {
              safeSet(() => saveErr = 'استنى الصورة تخلص رفع الأول');
              return;
            }
            safeSet(() {
              saving = true;
              saveErr = null;
            });
            final ok = await admin.addCategory(n, img.text.trim());
            safeSet(() => saving = false);
            if (!ok) {
              safeSet(() => saveErr = remote.adminWriteError());
              return;
            }
            if (!ctx.mounted) return;
            Navigator.of(ctx).pop();
          }

          final hasImage = img.text.trim().isNotEmpty;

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
                  _formField('رابط صورة القسم', img, hint: 'ارفع صورة من الجهاز أو الصق رابط'),
                  const SizedBox(height: 8),
                  Row(children: [
                    GestureDetector(
                      onTap: pickAndUpload,
                      child: Container(
                        height: 38,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: uploading ? C.soft : const Color(0xFFEAF1FF),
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
                    if (hasImage)
                      PImg(img.text, width: 54, height: 54, radius: BorderRadius.circular(10))
                    else
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: C.soft,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: C.line),
                        ),
                        child: const Icon(Icons.image_outlined, size: 20, color: C.grey),
                      ),
                    const SizedBox(width: 10),
                    Text(hasImage ? 'المعاينة' : 'مفيش صورة لسه',
                        style: ts(11, FontWeight.w600, C.grey)),
                  ]),
                  if (saveErr != null) ...[
                    const SizedBox(height: 12),
                    Row(children: [
                      const Icon(Icons.error_outline, size: 15, color: C.red),
                      const SizedBox(width: 5),
                      Expanded(child: Text(saveErr!, style: ts(11, FontWeight.w700, C.red))),
                    ]),
                  ],
                  const SizedBox(height: 18),
                  Row(children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: save,
                        child: Container(
                          height: 44,
                          decoration: BoxDecoration(
                            color: saving ? C.soft : C.blue,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Center(
                            child: Text(saving ? 'بيتحفظ...' : 'إضافة',
                                style: ts(13, FontWeight.w800, saving ? C.grey : Colors.white)),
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
                      final ph = normalizePhone(phone.text);
                      final u = user.text.trim();
                      final pw = pass.text.trim();
                      if (n.isEmpty || ph.isEmpty || u.isEmpty || pw.length < 6) {
                        setLocal(() => err = 'املأ الاسم والموبايل واسم الدخول، وكلمة مرور 6 حروف على الأقل');
                        return;
                      }
                      if (!RegExp(r'^\+?\d{8,15}$').hasMatch(ph)) {
                        setLocal(() => err = 'رقم الموبايل لازم يكون أرقام بس (8 لـ 15 رقم)');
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
       
        if (admin.live && c.id.isNotEmpty) ...[
          const SizedBox(width: 7),
          if (_deletingCouriers.contains(c.id))
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: C.red.withOpacity(0.09), borderRadius: BorderRadius.circular(9)),
            child: const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: C.red)),
            )
          else
          _iconBtn(Icons.delete_outline, C.red, () => _deleteCourier(c)),
          ],
        ]),
        const SizedBox(height: 6),
        Text(
          assigned.isEmpty
              ? 'مفيش طلبات مسندة'
              : 'مسند له: ${assigned.map((o) => '\u2066#${o.no}\u2069').join(' · ')}',
          style: ts(10, FontWeight.w600, assigned.isEmpty ? C.grey : C.ink, h: 1.5),
        ),
      ]),
    );
  }
Future<void> _deleteCourier(ACourier c) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text('حذف المندوب ${c.name}؟', style: ts(15, FontWeight.w900, C.ink)),
      content: Text('هيتم حذف حساب المندوب من لوحة التحكم. لو عليه طلبات مفتوحة لازم تسلّمها أو تقفلها الأول.',
                    style: ts(12, FontWeight.w600, C.grey, h: 1.7)),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('إلغاء', style: ts(12.5, FontWeight.w700, C.grey))),
        TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text('احذف', style: ts(12.5, FontWeight.w800, C.red))),
        ],
      ),
    );
  if (confirmed != true || !mounted || _deletingCouriers.contains(c.id)) return;

  setState(() => _deletingCouriers.add(c.id));
  final result = await admin.deleteCourier(c);
  if (!mounted) return;
  setState(() => _deletingCouriers.remove(c.id));

  final String message;
  final bool ok;
  if (result.status == CourierDeleteStatus.deleted) {
    message = 'اتمسح المندوب «${c.name}»';
    ok = true;
  } else if (result.status == CourierDeleteStatus.hasOpenOrders) {
    message = 'مش ممكن تمسح ${c.name}، لسه عليه طلبات مفتوحة. سلّم الطلبات أو اقفلها الأول.';
    ok = false;
  } else {
    message = result.error ?? remote.adminWriteError();
    ok = false;
  }
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(message, style: ts(12, FontWeight.w700, Colors.white)),
    backgroundColor: ok ? const Color(0xFF1FA463) : C.red,
    behavior: SnackBarBehavior.floating,
    ));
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

  Widget _stat(String label, String value, Color color, IconData icon, {double width = 190}) {
    return Container(
      width: width,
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
