import 'dart:async';
import 'package:flutter/foundation.dart';
import 'auth.dart';
import 'data.dart';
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
  final List<CartLine> lines;
  final DateTime placedAt;
  Order({
    required this.no,
    required this.date,
    required this.total,
    required this.status,
    required this.lines,
    this.phone = '',
    DateTime? placedAt,
  }) : placedAt = placedAt ?? DateTime.now();
  int get count => lines.fold(0, (a, l) => a + l.qty);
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

  /// تحديث الشاشات لما البيانات تتغير من بره (مثلاً من السيرفر).
  void refresh() => notifyListeners();

  bool get loggedIn => account != null;
  String? get name => account?.name;
  String? get phone => account?.phone;
  int get points => account?.points ?? 0;
  String get firstName => (account?.name ?? '').split(' ').first;

  int get count => cart.values.fold(0, (a, l) => a + l.qty);
  int get subtotal => cart.values.fold(0, (a, l) => a + l.p.price * l.qty);
  int get total => (subtotal - discount).clamp(0, 1 << 30);
  List<CartLine> get lines => cart.values.toList();

  int qtyOf(String id) => cart[id]?.qty ?? 0;

  void setLocation(GeoPoint p) {
    location = p;
    notifyListeners();
  }

  Future<void> initAuth() async {
    account = await authApi.session();
    await loadOrders();
    notifyListeners();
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
    account = null;
    notifyListeners();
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

  void applyCoupon(String code) {
    final c = code.trim().toUpperCase();
    coupon = c;
    if (c == 'HYPER10') {
      discount = (subtotal * 0.10).round();
    } else if (c == 'WELCOME25') {
      discount = subtotal >= 100 ? 25 : 0;
    } else {
      discount = 0;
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
    cart.clear();
    discount = 0;
    coupon = '';
    notifyListeners();
    // الطلب بيتبعت للسيرفر الحقيقي؛ لو فشل بنقول للعميل بدل ما نكدب عليه
    final saved = await remote.pushOrder(o,
        customerName: customerName ?? name,
        phone: customerPhone ?? phone,
        address: address);
    o.savedToServer = saved != null;
    // بنعرض للعميل نفس الرقم اللي على السيرفر، مش رقم محلي ممكن يتصادم معاه.
    final serverNo = int.tryParse(RegExp(r'\d+').stringMatch(saved ?? '') ?? '');
    if (saved != null && serverNo != null) o.no = serverNo;
    notifyListeners();
    return o;
  }

  void reorder(Order o) {
    for (final l in o.lines) {
      add(l.p, l.qty);
    }
  }

  void seed() {
    if (orders.isNotEmpty) return;
    final p1 = products.firstWhere((p) => p.id == 'p01');
    final p2 = products.firstWhere((p) => p.id == 'p02');
    final p7 = products.firstWhere((p) => p.id == 'p07');
    final p14 = products.firstWhere((p) => p.id == 'p14');
    orders.addAll([
      Order(no: 10258, date: '٦ ديسمبر ٢٠٢٥', total: 65, status: 'قيد التوصيل', lines: [CartLine(p1, 1), CartLine(p2, 1)], phone: '0100 123 4567', placedAt: DateTime.now().subtract(const Duration(minutes: 11))),
      Order(no: 10257, date: '٥ ديسمبر ٢٠٢٥', total: 122, status: 'تم التوصيل', lines: [CartLine(p14, 1), CartLine(p7, 1)], phone: '0111 987 6543'),
      Order(no: 10256, date: '٤ ديسمبر ٢٠٢٥', total: 27, status: 'تم التوصيل', lines: [CartLine(p7, 1)], phone: '0122 456 7890'),
    ]);
    lastNo = 10259;
  }

  static String _today() {
    final d = DateTime.now();
    const months = ['يناير','فبراير','مارس','أبريل','مايو','يونيو','يوليو','أغسطس','سبتمبر','أكتوبر','نوفمبر','ديسمبر'];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }
}

final app = AppState()..seed();
