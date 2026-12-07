import 'package:flutter/foundation.dart';
import 'data.dart';

class CartLine {
  final Product p;
  int qty;
  CartLine(this.p, this.qty);
}

class Order {
  final int no;
  final String date;
  final int total;
  String status;
  final List<CartLine> lines;
  Order({required this.no, required this.date, required this.total, required this.status, required this.lines});
  int get count => lines.fold(0, (a, l) => a + l.qty);
}

class AppState extends ChangeNotifier {
  final Map<String, CartLine> cart = {};
  final List<Order> orders = [];
  String? name;
  String? phone;
  String address = 'بني سويف - مركز بني سويف\nشارع الجمهورية - بجوار المسجد';
  String payment = 'cash';
  int lastNo = 10258;

  bool get loggedIn => name != null;
  int get count => cart.values.fold(0, (a, l) => a + l.qty);
  int get total => cart.values.fold(0, (a, l) => a + l.p.price * l.qty);
  List<CartLine> get lines => cart.values.toList();

  int qtyOf(String id) => cart[id]?.qty ?? 0;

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
    notifyListeners();
  }

  Order placeOrder() {
    final list = lines.map((l) => CartLine(l.p, l.qty)).toList();
    final o = Order(
      no: lastNo++,
      date: _today(),
      total: total,
      status: 'قيد التوصيل',
      lines: list,
    );
    orders.insert(0, o);
    cart.clear();
    notifyListeners();
    return o;
  }

  void login(String n, String p) {
    name = n;
    phone = p;
    notifyListeners();
  }

  void logout() {
    name = null;
    phone = null;
    notifyListeners();
  }

  void seed() {
    if (orders.isNotEmpty) return;
    final p1 = products.firstWhere((p) => p.id == 'p01');
    final p2 = products.firstWhere((p) => p.id == 'p02');
    final p7 = products.firstWhere((p) => p.id == 'p07');
    final p14 = products.firstWhere((p) => p.id == 'p14');
    orders.addAll([
      Order(no: 10258, date: '٦ ديسمبر ٢٠٢٥', total: 65, status: 'قيد التوصيل', lines: [CartLine(p1, 1), CartLine(p2, 1)]),
      Order(no: 10257, date: '٥ ديسمبر ٢٠٢٥', total: 122, status: 'تم التوصيل', lines: [CartLine(p14, 1), CartLine(p7, 1)]),
      Order(no: 10256, date: '٤ ديسمبر ٢٠٢٥', total: 27, status: 'تم التوصيل', lines: [CartLine(p7, 1)]),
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
