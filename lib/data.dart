import 'package:flutter/material.dart';

/// ألوان الهوية
class C {
  static const navy = Color(0xFF0A2C6D);
  static const blue = Color(0xFF1450C8);
  static const blue2 = Color(0xFF2E74E8);
  static const yellow = Color(0xFFFFC928);
  static const red = Color(0xFFE9232D);
  static const green = Color(0xFF12A150);
  static const ink = Color(0xFF10234A);
  static const bg = Color(0xFFF4F7FF);
  static const line = Color(0xFFE5EBF8);
  static const soft = Color(0xFFE8F0FF);
  static const white = Colors.white;
  static const grey = Color(0xFF7C879E);
}

/// كل صور المنتجات واللوجو في مكان واحد — تبديل الصور بيحصل هنا وبس.
class Img {
  static const logo = 'assets/logo.webp';
  static String p(String name) => 'assets/products/$name.jpg';
}

String money(num v) => '${v.toStringAsFixed(2)} ج.م';

/// نقطة على الخريطة.
class GeoPoint {
  final double lat;
  final double lng;
  const GeoPoint(this.lat, this.lng);
  String get label => '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}';
}

TextStyle ts(double size, FontWeight w, Color c, {double? h, double? ls}) => TextStyle(
      fontFamily: 'Cairo',
      fontSize: size,
      fontWeight: w,
      color: c,
      height: h,
      letterSpacing: ls,
    );

class Product {
  final String id;
  final String name;
  final String cat;
  /// مصدر صورة المنتج: ملف مضمّن (assets/products/...) أو رابط https.
  /// الداشبورد هيبعت الرابط هنا: بيتكتب في `products` تحت وبس، والشاشات
  /// بتقراه من `img` — مفيش صورة متكررة جوه أي ويدجت.
  final String img;
  final String unit;
  final String desc;
  final int price;
  final int? oldPrice;
  final double rating;
  final int reviews;
  final bool stock;

  const Product({
    required this.id,
    required this.name,
    required this.cat,
    required this.img,
    required this.price,
    required this.unit,
    required this.desc,
    this.oldPrice,
    this.rating = 4.8,
    this.reviews = 12,
    this.stock = true,
  });

  int get off =>
      oldPrice == null || oldPrice == 0 ? 0 : (((oldPrice! - price) / oldPrice!) * 100).round();
  bool get hasOffer => oldPrice != null;
}

class Cat {
  final String name;
  final String img;
  /// Database UUID; seed/demo categories may not have one.
  final String? id;
  const Cat(this.name, this.img, {this.id});
}

/// منطقة توصيل وسعرها. الأسعار بتيجي من قاعدة البيانات وبس، والسلة
/// بتعرضها للعميل — مفيش سعر مكتوب جوه التطبيق.
class Zone {
  final String id;
  final String name;
  final int fee;
  final int sort;
  const Zone(this.id, this.name, this.fee, {this.sort = 0});
}

const catsSeed = <Cat>[
  Cat('خضار وفاكهة', 'assets/products/tomato.jpg'),
  Cat('ألبان ومنتجاتها', 'assets/products/milk.jpg'),
  Cat('بقالة وجاف', 'assets/products/rice.jpg'),
  Cat('لحوم ودواجن', 'assets/products/meat.jpg'),
  Cat('منظفات', 'assets/products/cleaning2.jpg'),
  Cat('مشروبات', 'assets/products/juice.jpg'),
  Cat('مخبوزات', 'assets/products/bread.jpg'),
  Cat('مستلزمات منزلية', 'assets/products/household2.jpg'),
];

List<Cat> cats = catsSeed;
List<Product> products = productsSeed;

const productsSeed = <Product>[
  Product(id: 'p01', name: 'طماطم بلدي', cat: 'خضار وفاكهة', img: 'assets/products/tomato.jpg', price: 25, oldPrice: 30, unit: 'كيلو', desc: 'طماطم طازة بجودة عالية، مقطوفة كل يوم من السوق.'),
  Product(id: 'p02', name: 'موز بلدي', cat: 'خضار وفاكهة', img: 'assets/products/banana.jpg', price: 40, oldPrice: 47, unit: 'كيلو', desc: 'موز بلدي حلو ومستوي، مناسب للفطار والمدارس.', stock: false),
  Product(id: 'p03', name: 'خيار بلدي', cat: 'خضار وفاكهة', img: 'assets/products/cucumber.jpg', price: 18, oldPrice: 20, unit: 'كيلو', desc: 'خيار صغير مقرمش، طازج من المزرعة.'),
  Product(id: 'p04', name: 'تفاح أحمر', cat: 'خضار وفاكهة', img: 'assets/products/apple.jpg', price: 35, oldPrice: 40, unit: 'كيلو', desc: 'تفاح أحمر مستورد، حلو ومقرمش.'),
  Product(id: 'p05', name: 'برتقال', cat: 'خضار وفاكهة', img: 'assets/products/orange.jpg', price: 36, oldPrice: 40, unit: 'كيلو', desc: 'برتقال عصير، غني بفيتامين سي.'),
  Product(id: 'p06', name: 'عنب أخضر', cat: 'خضار وفاكهة', img: 'assets/products/grapes.jpg', price: 40, oldPrice: 47, unit: 'كيلو', desc: 'عنب أخضر حلو بدون بذر.'),
  Product(id: 'p07', name: 'لبن كامل الدسم', cat: 'ألبان ومنتجاتها', img: 'assets/products/milk.jpg', price: 27, oldPrice: 30, unit: 'لتر', desc: 'لبن كامل الدسم مبستر، مناسب للشرب والطبخ.'),
  Product(id: 'p08', name: 'جبنة بيضاء', cat: 'ألبان ومنتجاتها', img: 'assets/products/cheese.jpg', price: 45, oldPrice: 55, unit: 'نصف كيلو', desc: 'جبنة بيضاء مالحة، طازة ومضمونة.'),
  Product(id: 'p09', name: 'بيض أبيض', cat: 'ألبان ومنتجاتها', img: 'assets/products/eggs.jpg', price: 68, unit: 'طبق', desc: 'بيض أبيض طازج، طبق ٣٠ بيضة.'),
  Product(id: 'p10', name: 'لحمة بقري', cat: 'لحوم ودواجن', img: 'assets/products/meat.jpg', price: 320, oldPrice: 350, unit: 'كيلو', desc: 'لحمة بقري بلدي طازة، مقطعة أو صحيحة حسب الطلب.', stock: false),
  Product(id: 'p11', name: 'فراخ كاملة', cat: 'لحوم ودواجن', img: 'assets/products/chicken.jpg', price: 145, unit: 'كيلو', desc: 'فراخ بلدي طازة، من غير رأس ولا حواشي.'),
  Product(id: 'p12', name: 'أرز مصري', cat: 'بقالة وجاف', img: 'assets/products/rice.jpg', price: 32, unit: 'كيلو', desc: 'أرز مصري حبة قصيرة، بيستوي حلو.'),
  Product(id: 'p13', name: 'مكرونة', cat: 'بقالة وجاف', img: 'assets/products/pasta.jpg', price: 22, oldPrice: 26, unit: 'عبوة', desc: 'مكرونة ٤٠٠ جرام، كل الأنواع متاحة.', stock: false),
  Product(id: 'p14', name: 'زيت عباد الشمس', cat: 'بقالة وجاف', img: 'assets/products/oil.jpg', price: 95, oldPrice: 120, unit: 'لتر', desc: 'زيت عباد الشمس نقي، مناسب للقلي والطبخ.'),
  Product(id: 'p15', name: 'مياه معدنية', cat: 'مشروبات', img: 'assets/products/water.jpg', price: 8, unit: 'عبوة', desc: 'مياه معدنية ١.٥ لتر.'),
  Product(id: 'p16', name: 'عصير برتقال', cat: 'مشروبات', img: 'assets/products/juice.jpg', price: 35, oldPrice: 40, unit: 'لتر', desc: 'عصير برتقال طبيعي بدون سكر مضاف.'),
  Product(id: 'p17', name: 'منظف متعدد الاستخدام', cat: 'منظفات', img: 'assets/products/cleaning2.jpg', price: 42, oldPrice: 50, unit: 'عبوة', desc: 'منظف للأرضيات والأسطح، رائحة نفاذة ويدوم.'),
  Product(id: 'p18', name: 'عيش بلدي', cat: 'مخبوزات', img: 'assets/products/bread.jpg', price: 12, unit: 'ربطة', desc: 'عيش بلدي طازج من الفرن كل يوم.'),
];

List<Product> productsOf(String cat) => products.where((p) => p.cat == cat).toList();
List<Product> get offers => products.where((p) => p.hasOffer).toList();

/// أسماء إنجليزية للبحث: العميل بيكتب عربي أو إنجليزي.
const Map<String, String> enAlias = {
  'p01': 'tomato', 'p02': 'banana', 'p03': 'cucumber', 'p04': 'apple',
  'p05': 'orange', 'p06': 'grapes grape', 'p07': 'milk', 'p08': 'cheese',
  'p09': 'eggs egg', 'p10': 'meat beef', 'p11': 'chicken', 'p12': 'rice',
  'p13': 'pasta macaroni', 'p14': 'oil sunflower', 'p15': 'water',
  'p16': 'juice', 'p17': 'cleaner detergent', 'p18': 'bread',
};

/// تنظيف نص البحث: حروف صغيرة، من غير تشكيل ولا تطويل، وتوحيد الألف والياء والتاء المربوطة.
String normSearch(String s) {
  var t = s.toLowerCase().trim();
  t = t.replaceAll(RegExp(r'[\u064B-\u0652\u0670\u0640]'), '');
  t = t.replaceAll(RegExp('[\u0623\u0625\u0622]'), '\u0627');
  t = t.replaceAll('\u0649', '\u064A').replaceAll('\u0629', '\u0647');
  t = t.replaceAll(RegExp(r'\s+'), ' ');
  return t;
}

/// البحث في الكتالوج: الاسم + القسم + الوصف + الاسم الإنجليزي.
List<Product> searchProducts(String query) {
  final nq = normSearch(query);
  if (nq.isEmpty) return products;
  return products.where((p) {
    final hay = normSearch('${p.name} ${p.cat} ${p.desc} ${enAlias[p.id] ?? ''}');
    return hay.contains(nq);
  }).toList();
}

List<Product> substitutesFor(Product p) =>
    products.where((x) => x.cat == p.cat && x.id != p.id && x.stock).toList();

class Coupon {
  final String code;
  final String title;
  final String desc;
  const Coupon(this.code, this.title, this.desc);
}

const coupons = <Coupon>[
  Coupon('HYPER10', 'خصم 10%', 'على أي طلب من غير حد أدنى'),
  Coupon('WELCOME25', 'خصم 25 ج.م', 'على الطلبات فوق 100 ج.م'),
];
