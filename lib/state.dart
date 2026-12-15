import 'dart:async';
import 'package:flutter/foundation.dart';
import 'auth.dart';
import 'customer.dart';
import 'data.dart';
import 'numbers.dart';
import 'remote.dart';
import 'store.dart';

class CartLine {
  final Product p;
  int qty;
  CartLine(this.p, this.qty);
}

class Order {
  int no;
  final String date;
  final int total;
  final String phone;
  String status;
  /// هل الطلب اتسجل في السيرفر فعلاً؟ (لو لأ، الشاشة بتقول للعميل)
  bool savedToServer = false;
  /// كود استلام الطلب: بيثبت إن اللي بيقرأ موقع المندوب هو صاحب الطلب.
  String? claimKey;
  final List<CartLine> lines;
  final DateTime placedAt;
  /// عدد المنتجات جاي من السيرفر (سجل الطلبات) لما السطور المحلية مش موجودة.
  final int? serverCount;
  Order({
    required this.no,
    required this.date,
    required this.total,
    required this.status,
    required this.lines,
    this.phone = '',
    this.serverCount,
    DateTime? placedAt,
  }) : placedAt = placedAt ?? DateTime.now();
  int get count => serverCount ?? lines.fold(0, (a, l) => a + l.qty);
}

class AppState extends ChangeNotifier {
  final Map<String, CartLine> cart = {};
  final List<Order> orders = [];
  Account? account;
  String address = 'بني سويف - مركز بني سويف\nشارع الجمهورية - بجوار المسجد';
  String payment = 'cash';
  int lastNo = 10258;
  GeoPoint? location;
  String coupon = '';
  int discount = 0;

  /// مناطق التوصيل وأسعارها من السيرفر. السعر بيتحسب من هنا للعرض بس،
  /// والرقم اللي بيتحفظ هو اللي السيرفر بيحسبه بنفسه من نفس الجدول.
  final List<Zone> zones = [];
  /// المنطقة اللي العميل اختارها في السلة.
  Zone? zone;

  int get zoneFee => zone?.fee ?? 0;
  bool get hasZone => zone != null;

  /// تحديث الشاشات لما البيانات تتغير من بره (مثلاً من السيرفر).
  void refresh() => notifyListeners();

  bool get loggedIn => account != null;
  String? get name => account?.name;
  String? get phone => account?.phone;
  int get points => account?.points ?? 0;
  String get firstName => (account?.name ?? '').split(' ').first;

  int get count => cart.values.fold(0, (a, l) => a + l.qty);
  int get subtotal => cart.values.fold(0, (a, l) => a + l.p.price * l.qty);
  int get total => (subtotal - discount + zoneFee).clamp(0, 1 << 30);
  List<CartLine> get lines => cart.values.toList();

  int qtyOf(String id) => cart[id]?.qty ?? 0;

  void setLocation(GeoPoint p) {
    location = p;
    notifyListeners();
  }

  /// بتتنادى لما الكتالوج يحمّل من السيرفر. لو المنطقة المختارة اتغير سعرها
  /// أو اتشالت من الداشبورد، الاختيار بيتصلّح على الجديد.
  void setZones(List<Zone> list) {
    zones
      ..clear()
      ..addAll(list);
    if (zone != null) {
      final match = zones.where((z) => z.name == zone!.name).toList();
      zone = match.isEmpty ? null : match.first;
    }
    notifyListeners();
  }

  void setZone(Zone? z) {
    zone = z;
    notifyListeners();
  }

  /// طلبات الحساب من السيرفر (عشان «طلباتي» تفضل موجودة بعد إعادة تحميل الصفحة).
  final List<Order> serverOrders = [];
  /// عناوين التوصيل المحفوظة على السيرفر.
  final List<CustomerAddress> addresses = [];
  bool serverOrdersLoaded = false;

  Future<void> initAuth() async {
    account = await authApi.session();
    await _restoreCustomer();
    await loadOrders();
    notifyListeners();
  }

  /// لو فيه جلسة عميل محفوظة على الجهاز، بنجيب الاسم والطلبات والعناوين من السيرفر.
  Future<void> _restoreCustomer() async {
    final tok = await customerApi.restore();
    if ((tok ?? '').isEmpty) return;
    final me = await customerApi.me();
    if (me['ok'] != true) return;
    account = Account(
      name: (me['name'] ?? '').toString(),
      phone: (me['phone'] ?? '').toString(),
      since: account?.since ?? '',
    );
    await loadServerOrders();
    await loadAddresses();
  }

  Future<void> loadServerOrders() async {
    if (!loggedIn) return;
    final rows = await customerApi.orders();
    serverOrders
      ..clear()
      ..addAll(rows.map(_orderFromServer));
    serverOrdersLoaded = true;
    notifyListeners();
  }

  Order _orderFromServer(Map<String, dynamic> r) {
    final no = int.tryParse(RegExp(r'\d+').stringMatch('${r['order_number']}') ?? '') ?? 0;
    final at = DateTime.tryParse('${r['created_at']}')?.toLocal() ?? DateTime.now();
    return Order(
      no: no,
      date: _dateLabel(at),
      total: (r['total'] as num?)?.toInt() ?? 0,
      status: Remote.arStatus('${r['status']}'),
      lines: const [],
      phone: (r['payment_method'] ?? '').toString(),
      serverCount: (r['items'] as num?)?.toInt() ?? 0,
      placedAt: at,
    );
  }

  static String _dateLabel(DateTime d) {
    const months = ['يناير','فبراير','مارس','أبريل','مايو','يونيو','يوليو','أغسطس','سبتمبر','أكتوبر','نوفمبر','ديسمبر'];
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '${d.day} ${months[d.month - 1]} ${d.year} - $h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'ص' : 'م'}';
  }

  Future<void> loadAddresses() async {
    if (!loggedIn) return;
    final list = await customerApi.addresses();
    addresses
      ..clear()
      ..addAll(list);
    final def = addresses.where((a) => a.isDefault).toList();
    if (def.isNotEmpty) address = def.first.address;
    notifyListeners();
  }

  Future<CustomerAddress?> addAddress(String text, {String label = 'المنزل', double? lat, double? lng}) async {
    final r = await customerApi.addAddress(
        address: text, label: label, lat: lat, lng: lng, isDefault: addresses.isEmpty);
    if (r['ok'] != true) return null;
    await loadAddresses();
    for (final a in addresses) {
      if (a.id == '${r['id']}') return a;
    }
    return null;
  }

  Future<void> deleteAddress(String id) async {
    await customerApi.deleteAddress(id);
    await loadAddresses();
  }

  Future<void> setDefaultAddress(String id) async {
    await customerApi.setDefaultAddress(id);
    await loadAddresses();
  }

  /// دخول بحساب على السيرفر. بيرجع رسالة الخطأ لو فشل، أو null لو نجح.
  Future<String?> signInServer(String phone, String password) async {
    final r = await customerApi.signIn(phone: phone, password: password);
    if (r['ok'] != true) return (r['error'] ?? 'مش عارفين ندخلك، جرب تاني').toString();
    account = Account(
      name: (r['name'] ?? '').toString(),
      phone: (r['phone'] ?? '').toString(),
      since: _todayLabel(),
    );
    await loadServerOrders();
    await loadAddresses();
    notifyListeners();
    return null;
  }

  /// حساب جديد على السيرفر. بيرجع رسالة الخطأ أو null.
  Future<String?> signUpServer(String name, String phone, String password) async {
    final r = await customerApi.signUp(name: name, phone: phone, password: password);
    if (r['ok'] != true) return (r['error'] ?? 'معرفناش نعمل الحساب، جرب تاني').toString();
    account = Account(
      name: (r['name'] ?? name).toString(),
      phone: (r['phone'] ?? phone).toString(),
      since: _todayLabel(),
    );
    await loadServerOrders();
    await loadAddresses();
    notifyListeners();
    return null;
  }

  static String _todayLabel() {
    final d = DateTime.now();
    const months = ['يناير','فبراير','مارس','أبريل','مايو','يونيو','يوليو','أغسطس','سبتمبر','أكتوبر','نوفمبر','ديسمبر'];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  Future<void> loadOrders() async {
    final m = await ordersApi.statuses();
    for (final o in orders) {
      final s = m[o.no];
      if (s != null) o.status = s;
    }
  }

  Future<void> setOrderStatus(int no, String status) async {
    for (final o in orders) {
      if (o.no == no) o.status = status;
    }
    await ordersApi.setStatus(no, status);
    notifyListeners();
  }

  Future<void> signUp(String n, String p) async {
    account = await authApi.signUp(name: n, phone: p);
    notifyListeners();
  }

  Future<bool> signIn(String p) async {
    try {
      account = await authApi.signIn(phone: p);
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> logout() async {
    await authApi.signOut();
    await customerApi.signOut();
    account = null;
    serverOrders.clear();
    addresses.clear();
    serverOrdersLoaded = false;
    notifyListeners();
  }

  /// حذف الحساب: بيرجع null لو نجح، أو رسالة الخطأ اللي تتعرض للعميل.
  Future<String?> deleteAccount(String password) async {
    final r = await customerApi.deleteAccount(password);
    if (r['ok'] != true) {
      return (r['error'] ?? 'مش عارفين نحذف الحساب دلوقتي، جرب تاني').toString();
    }
    await authApi.signOut();
    account = null;
    serverOrders.clear();
    addresses.clear();
    serverOrdersLoaded = false;
    notifyListeners();
    return null;
  }

  Future<void> addPoints(int n) async {
    if (account == null) return;
    account = account!.copyWith(points: account!.points + n);
    await authApi.save(account!);
    notifyListeners();
  }

  void add(Product p, [int q = 1]) {
    final l = cart[p.id];
    if (l == null) {
      cart[p.id] = CartLine(p, q);
    } else {
      l.qty += q;
    }
    notifyListeners();
  }

  void inc(String id) {
    final l = cart[id];
    if (l != null) {
      l.qty++;
      notifyListeners();
    }
  }

  void dec(String id) {
    final l = cart[id];
    if (l == null) return;
    l.qty--;
    if (l.qty <= 0) cart.remove(id);
    notifyListeners();
  }

  void removeLine(String id) {
    cart.remove(id);
    notifyListeners();
  }

  void clear() {
    cart.clear();
    discount = 0;
    coupon = '';
    notifyListeners();
  }

  /// الكود بيتحقق منه على السيرفر — التطبيق مابقاش بيعرف الكوبونات من نفسه.
  String? couponError;
  bool couponBusy = false;

  Future<void> applyCouponServer(String code) async {
    final c = normalizeDigits(code).trim().toUpperCase();
    if (c.isEmpty) {
      coupon = '';
      discount = 0;
      couponError = 'اكتب كود الأول';
      notifyListeners();
      return;
    }
    couponBusy = true;
    couponError = null;
    notifyListeners();
    final r = await remote.couponCheck(c, subtotal);
    couponBusy = false;
    if (r != null && r['ok'] == true) {
      coupon = (r['code'] ?? c).toString();
      discount = ((r['discount'] as num?) ?? 0).round();
      couponError = null;
    } else {
      coupon = '';
      discount = 0;
      couponError = (r?['error'] ?? 'مقدرتش أتأكد من الكود، جرب تاني').toString();
    }
    notifyListeners();
  }

  void clearCoupon() {
    coupon = '';
    discount = 0;
    notifyListeners();
  }

  /// الاسم والرقم بيجوا من شاشة إتمام الطلب نفسها. لو مش موجودين بنرفض الطلب
  /// في الشاشة قبل ما نبعته — مفيش داعي نسجل أرقام وهمية زي 01000000000.
  Future<Order> placeOrder({String? customerName, String? customerPhone}) async {
    final list = lines.map((l) => CartLine(l.p, l.qty)).toList();
    final o = Order(
      no: lastNo++,
      date: _today(),
      total: total,
      status: 'قيد التوصيل',
      lines: list,
      phone: (customerPhone ?? phone ?? account?.phone ?? ''),
    );
    orders.insert(0, o);
    final earned = (total / 10).floor();
    if (account != null) {
      // الاسم بس لو الحساب لسه من غير اسم. عنوان التوصيل بيتحدد كل طلب لوحده،
      // ومش بيتكتب على حساب العميل.
      account = account!.copyWith(
        points: account!.points + earned,
        name: account!.name.isEmpty ? (customerName ?? '') : null,
      );
      authApi.save(account!);
    }
    final usedCoupon = coupon;
    final usedDiscount = discount;
    cart.clear();
    discount = 0;
    coupon = '';
    couponError = null;
    notifyListeners();
    // الطلب بيتبعت للسيرفر الحقيقي؛ لو فشل بنقول للعميل بدل ما نكدب عليه
    final saved = await remote.pushOrder(o,
        customerName: customerName ?? name,
        phone: customerPhone ?? phone,
        address: address,
        couponCode: usedCoupon,
        discount: usedDiscount,
        zone: zone?.name);
    o.savedToServer = saved != null;
    o.claimKey = remote.lastClaimKey;
    // بنعرض للعميل نفس الرقم اللي على السيرفر، مش رقم محلي ممكن يتصادم معاه.
    final serverNo = int.tryParse(RegExp(r'\d+').stringMatch(saved ?? '') ?? '');
    if (saved != null && serverNo != null) o.no = serverNo;
    if (o.claimKey != null) {
      await remote.rememberClaim(o.no, o.claimKey!);
    }
    notifyListeners();
    return o;
  }

  void reorder(Order o) {
    for (final l in o.lines) {
      add(l.p, l.qty);
    }
  }

  static String _today() {
    final d = DateTime.now();
    const months = ['يناير','فبراير','مارس','أبريل','مايو','يونيو','يوليو','أغسطس','سبتمبر','أكتوبر','نوفمبر','ديسمبر'];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }
}

final app = AppState();
