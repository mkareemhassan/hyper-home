import 'package:flutter/material.dart';

void main() => runApp(const HyperHomeApp());

const navy = Color(0xFF063A8C);
const blue = Color(0xFF0757D5);
const yellow = Color(0xFFFFC928);
const red = Color(0xFFE9232D);
const ink = Color(0xFF10234A);
const pale = Color(0xFFF4F7FF);

class HyperHomeApp extends StatelessWidget {
  const HyperHomeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'هايبر هوم',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: pale,
        colorScheme: ColorScheme.fromSeed(seedColor: blue),
        fontFamily: 'Arial',
      ),
      home: const StoreShell(),
    );
  }
}

class Product {
  final String name;
  final String category;
  final String emoji;
  final int price;
  final int? oldPrice;
  const Product(this.name, this.category, this.emoji, this.price, {this.oldPrice});
}

const products = <Product>[
  Product('طماطم بلدي', 'خضار وفاكهة', '🍅', 25, oldPrice: 30),
  Product('موز بلدي', 'خضار وفاكهة', '🍌', 40, oldPrice: 47),
  Product('لبن كامل الدسم', 'ألبان ومنتجاتها', '🥛', 27, oldPrice: 30),
  Product('زيت عباد الشمس', 'بقالة وجاف', '🫒', 95, oldPrice: 120),
  Product('بيض أبيض', 'ألبان ومنتجاتها', '🥚', 68),
  Product('فراخ كاملة', 'لحوم ودواجن', '🍗', 145),
  Product('منظف متعدد الاستخدام', 'منظفات', '🧴', 42, oldPrice: 50),
  Product('أرز مصري', 'بقالة وجاف', '🍚', 32),
];

const categories = [
  ('خضار وفاكهة', '🥬'),
  ('ألبان ومنتجاتها', '🧀'),
  ('بقالة وجاف', '🛒'),
  ('لحوم ودواجن', '🍗'),
  ('منظفات', '🧴'),
  ('مشروبات', '🥤'),
];

class StoreShell extends StatefulWidget {
  const StoreShell({super.key});
  @override
  State<StoreShell> createState() => _StoreShellState();
}

class _StoreShellState extends State<StoreShell> {
  int tab = 0;
  final Map<Product, int> cart = {};
  String selectedCategory = 'الكل';

  int get cartCount => cart.values.fold(0, (a, b) => a + b);
  int get total => cart.entries.fold(0, (a, e) => a + e.key.price * e.value);

  void add(Product p) => setState(() => cart[p] = (cart[p] ?? 0) + 1);
  void change(Product p, int delta) => setState(() {
    final next = (cart[p] ?? 0) + delta;
    if (next <= 0) {
      cart.remove(p);
    } else {
      cart[p] = next;
    }
  });

  @override
  Widget build(BuildContext context) {
    final pages = [
      homePage(),
      cartPage(),
      ordersPage(),
      profilePage(),
    ];
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(child: pages[tab]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          backgroundColor: Colors.white,
          indicatorColor: const Color(0xFFE8F0FF),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
            NavigationDestination(icon: Icon(Icons.shopping_bag_outlined), selectedIcon: Icon(Icons.shopping_bag), label: 'السلة'),
            NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'طلباتي'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'حسابي'),
          ],
        ),
      ),
    );
  }

  Widget homePage() {
    final visible = selectedCategory == 'الكل'
        ? products
        : products.where((p) => p.category == selectedCategory).toList();
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: Container(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [navy, blue], begin: Alignment.topRight, end: Alignment.bottomLeft),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
          ),
          child: Column(children: [
            Row(children: [
              const Icon(Icons.location_on, color: yellow),
              const SizedBox(width: 6),
              const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('التوصيل إلى', style: TextStyle(color: Colors.white70, fontSize: 12)),
                Text('بني سويف، مصر', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ])),
              Stack(children: [
                IconButton(onPressed: () {}, icon: const Icon(Icons.notifications_none, color: Colors.white, size: 28)),
                Positioned(right: 7, top: 7, child: CircleAvatar(radius: 7, backgroundColor: red)),
              ]),
            ]),
            const SizedBox(height: 4),
            const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.shopping_cart, color: yellow, size: 30),
              SizedBox(width: 9),
              Text('هايبر هوم', style: TextStyle(color: Colors.white, fontSize: 31, fontWeight: FontWeight.w900)),
            ]),
            const Text('HYPER HOME', style: TextStyle(color: yellow, fontWeight: FontWeight.bold, letterSpacing: 3)),
            const SizedBox(height: 18),
            TextField(
              textAlign: TextAlign.right,
              decoration: InputDecoration(
                hintText: 'ابحث عن منتج...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 5),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
              ),
            ),
          ]),
        )),
        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          child: Container(
            height: 155,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(colors: [Color(0xFF062D75), Color(0xFF0A65D8)]),
            ),
            child: Row(children: [
              const Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('كل احتياجاتك', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
                Text('في مكان واحد', style: TextStyle(color: yellow, fontSize: 25, fontWeight: FontWeight.w900)),
                SizedBox(height: 8),
                Text('بأفضل الأسعار', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
              ])),
              const Text('🛒🥬🍅', style: TextStyle(fontSize: 42)),
            ]),
          ),
        )),
        SliverToBoxAdapter(child: sectionTitle('تسوق حسب القسم', 'عرض الكل')),
        SliverToBoxAdapter(child: SizedBox(
          height: 105,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            scrollDirection: Axis.horizontal,
            itemCount: categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 9),
            itemBuilder: (_, i) {
              final c = categories[i];
              final active = selectedCategory == c.$1;
              return InkWell(
                onTap: () => setState(() => selectedCategory = active ? 'الكل' : c.$1),
                child: Container(
                  width: 94,
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(color: active ? const Color(0xFFE3EDFF) : Colors.white, borderRadius: BorderRadius.circular(17), border: Border.all(color: active ? blue : const Color(0xFFE5EBF8))),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(c.$2, style: const TextStyle(fontSize: 30)),
                    const SizedBox(height: 5),
                    Text(c.$1, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: ink)),
                  ]),
                ),
              );
            },
          ),
        )),
        SliverToBoxAdapter(child: sectionTitle(selectedCategory == 'الكل' ? 'عروض اليوم' : selectedCategory, 'مشاهدة الكل')),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 22),
          sliver: SliverGrid(
            delegate: SliverChildBuilderDelegate(
              (context, i) => productCard(visible[i]),
              childCount: visible.length,
            ),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: .78, crossAxisSpacing: 11, mainAxisSpacing: 11),
          ),
        ),
      ],
    );
  }

  Widget sectionTitle(String title, String action) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 17, 16, 10),
    child: Row(children: [
      Expanded(child: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: ink))),
      Text(action, style: const TextStyle(color: blue, fontWeight: FontWeight.bold)),
    ]),
  );

  Widget productCard(Product p) => Container(
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE8EDFA))),
    child: Column(children: [
      Expanded(child: Stack(children: [
        Center(child: Text(p.emoji, style: const TextStyle(fontSize: 62))),
        if (p.oldPrice != null) Positioned(top: 9, right: 9, child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(color: red, borderRadius: BorderRadius.circular(9)),
          child: const Text('عرض', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
        )),
        Positioned(left: 8, bottom: 7, child: IconButton.filled(
          style: IconButton.styleFrom(backgroundColor: blue, foregroundColor: Colors.white, minimumSize: const Size(35, 35)),
          onPressed: () => add(p),
          icon: const Icon(Icons.add, size: 20),
        )),
      ])),
      Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 10), child: Column(children: [
        Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, color: ink)),
        const SizedBox(height: 4),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('${p.price} ج.م', style: const TextStyle(color: red, fontWeight: FontWeight.w900, fontSize: 16)),
          if (p.oldPrice != null) ...[
            const SizedBox(width: 6),
            Text('${p.oldPrice}', style: const TextStyle(color: Colors.grey, decoration: TextDecoration.lineThrough, fontSize: 11)),
          ],
        ]),
      ])),
    ]),
  );

  Widget cartPage() => Padding(
    padding: const EdgeInsets.all(18),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('سلة المشتريات', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: ink)),
      const SizedBox(height: 15),
      if (cart.isEmpty) const Expanded(child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.shopping_cart_outlined, size: 70, color: blue),
        SizedBox(height: 12),
        Text('السلة فارغة حالياً', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        Text('ابدأ بإضافة المنتجات التي تحتاجها'),
      ]))) else ...[
        Expanded(child: ListView(children: cart.entries.map((e) => Card(
          color: Colors.white,
          child: ListTile(
            leading: Text(e.key.emoji, style: const TextStyle(fontSize: 30)),
            title: Text(e.key.name, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${e.key.price} ج.م × ${e.value}'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(onPressed: () => change(e.key, -1), icon: const Icon(Icons.remove_circle_outline)),
              Text('${e.value}', style: const TextStyle(fontWeight: FontWeight.bold)),
              IconButton(onPressed: () => change(e.key, 1), icon: const Icon(Icons.add_circle, color: blue)),
            ]),
          ),
        )).toList())),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('الإجمالي', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              Text('$total ج.م', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: red)),
            ]),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: ink, padding: const EdgeInsets.all(15)),
              onPressed: () => showDialog(context: context, builder: (_) => AlertDialog(
                title: const Text('تأكيد الطلب'),
                content: const Text('دي نسخة تجريبية. هنضيف بيانات العنوان والدفع وربط الطلبات في المرحلة التالية.'),
                actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('تمام'))],
              )),
              child: const Text('إتمام الطلب', style: TextStyle(fontWeight: FontWeight.w900)),
            )),
          ]),
        ),
      ],
    ]),
  );

  Widget ordersPage() => const Center(child: Padding(
    padding: EdgeInsets.all(28),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.receipt_long, size: 68, color: blue),
      SizedBox(height: 12),
      Text('طلباتي', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: ink)),
      SizedBox(height: 6),
      Text('ستظهر طلباتك هنا بعد ربط التطبيق بنظام الطلبات.', textAlign: TextAlign.center),
    ]),
  ));

  Widget profilePage() => ListView(padding: const EdgeInsets.all(18), children: [
    const Text('حسابي', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: ink)),
    const SizedBox(height: 18),
    const CircleAvatar(radius: 42, backgroundColor: Color(0xFFE4EDFF), child: Icon(Icons.person, size: 48, color: blue)),
    const SizedBox(height: 10),
    const Center(child: Text('أهلاً بك في هايبر هوم', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
    const SizedBox(height: 20),
    for (final item in [
      (Icons.location_on_outlined, 'عناوين التوصيل'),
      (Icons.payment_outlined, 'طرق الدفع'),
      (Icons.notifications_none, 'الإشعارات'),
      (Icons.support_agent, 'الدعم والمساعدة'),
      (Icons.info_outline, 'عن التطبيق'),
    ]) Card(color: Colors.white, child: ListTile(leading: Icon(item.$1, color: blue), title: Text(item.$2), trailing: const Icon(Icons.chevron_left))),
  ]);
}
