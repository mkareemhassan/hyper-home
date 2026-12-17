import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'customer.dart';
import 'data.dart';
import 'state.dart';
import 'features.dart';
import 'map_picker.dart';
import 'numbers.dart';
import 'remote.dart';
import 'store.dart';
import 'widgets.dart';

// ============================ الرئيسية ============================
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final list = q.isEmpty
        ? products
        : searchProducts(q);
    return AnimatedBuilder(
      animation: app,
      builder: (context, _) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: ListView(
        padding: EdgeInsets.zero,
        children: [
          _header(context),
          if (q.isEmpty) ...[
            _promo(),
            _cats(context),
            _offersHead(context),
            _offers(context),
            const ReorderCard(),
          ],
          SectionHead(q.isEmpty ? 'كل المنتجات' : 'نتيجة البحث'),
          _grid(context, list),
          const SizedBox(height: 16),
        ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Column(children: [
          Container(
            height: 76 + top,
            padding: EdgeInsets.fromLTRB(16, top + 10, 16, 0),
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [Color(0xFF0B2E72), Color(0xFF123E9B)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.notifications_none, color: Colors.white, size: 26),
              const Spacer(),
              GestureDetector(
                onTap: () => go(context, const AddressesScreen()),
                child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Row(children: [
                    Text('بني سويف', style: ts(14, FontWeight.w800, Colors.white)),
                    const SizedBox(width: 4),
                    const Icon(Icons.location_on, color: C.yellow, size: 18),
                  ]),
                  const SizedBox(height: 3),
                  Row(children: [
                    Text('عناوين التوصيل', style: ts(9, FontWeight.w600, Colors.white70)),
                    const Icon(Icons.keyboard_arrow_down, color: Colors.white70, size: 14),
                  ]),
                ]),
              ),
            ]),
          ),
          Container(
            height: 58,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            ),
            child: Row(children: [
              Expanded(
                child: Container(
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(21),
                    border: Border.all(color: C.line),
                  ),
                  child: Row(children: [
                    const Icon(Icons.search, color: C.grey, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        onChanged: (v) => setState(() => q = v.trim()),
                        textAlign: TextAlign.right,
                        style: ts(12, FontWeight.w600, C.ink),
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: 'ابحث عن منتج ...',
                          hintStyle: ts(11, FontWeight.w500, C.grey),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: () => go(context, const CartScreen()),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: C.line),
                  ),
                  child: Stack(clipBehavior: Clip.none, children: [
                    const Center(child: Icon(Icons.shopping_cart_outlined, color: C.blue, size: 22)),
                    Positioned(
                      top: -6,
                      left: -6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(color: C.red, borderRadius: BorderRadius.circular(9)),
                        child: Text('${app.count}', style: ts(9, FontWeight.w800, Colors.white)),
                      ),
                    ),
                  ]),
                ),
              ),
            ]),
          ),
        ]),
        Positioned(
          top: top + 7,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              // اللوجو لازم يفضل جوه الشريط الأزرق: 62 ارتفاع والبار 76،
              // فمفيش جزء منه ينزل على خانة البحث تحت.
              child: SizedBox(width: 90, height: 62, child: Image.asset(Img.logo, fit: BoxFit.contain)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _round(IconData icon, {int badge = 0}) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.14), borderRadius: BorderRadius.circular(12)),
      child: Stack(alignment: Alignment.center, children: [
        Icon(icon, color: Colors.white, size: 21),
        if (badge > 0)
          Positioned(
            top: 4,
            right: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(color: C.yellow, borderRadius: BorderRadius.circular(8)),
              child: Text('$badge', style: ts(9, FontWeight.w800, C.ink)),
            ),
          ),
      ]),
    );
  }

  Widget _promo() {
    // البانر النهائي من تصميم كريم: صورة واحدة بنسبة أبعادها (1600×600)،
    // عرض كامل من غير حواف ولا كارت، والطول بيتبع العرض — مفيش قص بيأكل السلة أو النص.
    return AspectRatio(
      aspectRatio: 1600 / 600,
      child: Image.asset(
        'assets/banner_final_v2.webp',
        width: double.infinity,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        gaplessPlayback: true,
      ),
    );
  }

  Widget _cats(BuildContext context) {
    const order = ['منظفات', 'لحوم ودواجن', 'بقالة وجاف', 'ألبان ومنتجاتها', 'خضار وفاكهة'];
    final all = <Widget>[
      _catCard(context, null, 'المزيد', const Icon(Icons.more_horiz, color: C.blue, size: 22),
          () => go(context, const CategoriesScreen())),
      for (final name in order)
        ...cats.where((c) => c.name == name).map(
            (c) => _catCard(context, c.img, c.name, null, () => go(context, CategoryScreen(c.name)))),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
      child: Row(
        children: [
          for (var i = 0; i < all.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(child: all[i]),
          ],
        ],
      ),
    );
  }

  Widget _catCard(BuildContext context, String? img, String label, Widget? icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(3, 5, 3, 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: C.line),
        ),
        child: Column(children: [
          SizedBox(
            width: 40,
            height: 40,
            child: icon ?? ClipRRect(borderRadius: BorderRadius.circular(8), child: PImg(img!)),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: ts(8, FontWeight.w700, C.ink, h: 1.25),
          ),
        ]),
      ),
    );
  }

  Widget _offersHead(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 10),
      child: Row(children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(color: C.red, borderRadius: BorderRadius.circular(6)),
          child: Center(child: Text('%', style: ts(11, FontWeight.w900, Colors.white))),
        ),
        const SizedBox(width: 6),
        Text('عروض اليوم', style: ts(15, FontWeight.w900, C.ink)),
        const Spacer(),
        GestureDetector(
          onTap: () => go(context, const CategoriesScreen()),
          child: Row(children: [
            Text('مشاهدة الكل', style: ts(11, FontWeight.w700, C.ink)),
            const Icon(Icons.chevron_left, size: 16, color: C.ink),
          ]),
        ),
      ]),
    );
  }

  Widget _offers(BuildContext context) {
    final list = offers;
    if (MediaQuery.of(context).size.width >= 900) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [for (final p in list) _OfferCard(p, width: 170, imageHeight: 110)],
        ),
      );
    }
    return SizedBox(
      height: 168,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(width: 9),
        itemBuilder: (context, i) => _OfferCard(list[i]),
      ),
    );
  }

  Widget _grid(BuildContext context, List<Product> list) {
    if (list.isEmpty) {
      final empty = remote.catalogEmpty;
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Column(children: [
          Icon(empty ? Icons.storefront_outlined : Icons.search_off, size: 42, color: C.grey),
          const SizedBox(height: 10),
          Text(empty ? 'المتجر لسه بيتجهّز' : 'مفيش منتج بالاسم ده',
              style: ts(14, FontWeight.w700, C.ink)),
          if (empty) ...[
            const SizedBox(height: 6),
            Text('مفيش منتجات متاحة دلوقتي. جرّب تاني بعد شوية.',
                textAlign: TextAlign.center, style: ts(12, FontWeight.w600, C.grey)),
          ],
        ]),
      );
    }
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final cols = w >= 1150 ? 6 : (w >= 950 ? 5 : (w >= 720 ? 4 : 2));
      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: list.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: cols >= 4 ? 0.80 : 0.72,
        ),
        itemBuilder: (context, i) => ProductCard(list[i]),
      );
    });
  }
}

class _OfferCard extends StatelessWidget {
  final Product p;
  final double width;
  final double imageHeight;
  const _OfferCard(this.p, {this.width = 86, this.imageHeight = 64});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => go(context, ProductScreen(p)),
      child: SizedBox(
        width: width,
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: C.line),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                height: imageHeight,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                  child: Stack(fit: StackFit.expand, children: [
                    PImg(p.img),
                    if (p.hasOffer) Positioned(top: 6, left: 6, child: OffBadge(p.off)),
                    if (!p.stock)
                      Positioned.fill(
                        child: Container(
                          color: const Color(0xB8FFFFFF),
                          alignment: Alignment.center,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(color: C.ink, borderRadius: BorderRadius.circular(8)),
                            child: Text('غير متوفر', style: ts(10, FontWeight.w800, Colors.white)),
                          ),
                        ),
                      ),
                  ]),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 5, 6, 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(9, FontWeight.w700, C.ink)),
                  const SizedBox(height: 3),
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight,
                    child: Text(money(p.price), style: ts(11, FontWeight.w800, C.red))),
                  if (p.hasOffer)
                    FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight,
                      child: Text(money(p.oldPrice!),
                          style: ts(8, FontWeight.w500, C.grey).copyWith(decoration: TextDecoration.lineThrough))),
                ]),
              ),
            ]),
          ),
          if (p.stock)
            Positioned(
              right: 6,
              bottom: 26,
              child: GestureDetector(
                onTap: () => app.add(p),
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(color: C.blue, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                  child: const Icon(Icons.add, size: 15, color: Colors.white),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

class ProductCard extends StatelessWidget {
  final Product p;
  const ProductCard(this.p, {super.key});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => go(context, ProductScreen(p)),
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: C.line),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                child: Stack(fit: StackFit.expand, children: [
                  PImg(p.img),
                  if (p.hasOffer) Positioned(top: 8, left: 8, child: OffBadge(p.off)),
                  if (!p.stock)
                    Positioned.fill(
                      child: Container(
                        color: const Color(0xB8FFFFFF),
                        alignment: Alignment.center,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: C.ink, borderRadius: BorderRadius.circular(8)),
                          child: Text('غير متوفر', style: ts(10, FontWeight.w800, Colors.white)),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 42, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, FontWeight.w700, C.ink)),
                const SizedBox(height: 4),
                Text(money(p.price), style: ts(13, FontWeight.w800, C.red)),
                if (p.hasOffer)
                  Text(money(p.oldPrice!),
                      style: ts(10, FontWeight.w500, C.grey).copyWith(decoration: TextDecoration.lineThrough)),
              ]),
            ),
          ]),
        ),
        if (p.stock)
          Positioned(
            right: 8,
            bottom: 10,
            child: GestureDetector(
              onTap: () => app.add(p),
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(color: C.blue, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                child: const Icon(Icons.add, size: 15, color: Colors.white),
              ),
            ),
          ),
      ]),
    );
  }
}

// ============================ كل الأقسام ============================
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        const TopBar('الأقسام'),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: cats.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: (MediaQuery.of(context).size.width / 200).floor().clamp(2, 6),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.95,
            ),
            itemBuilder: (context, i) {
              final c = cats[i];
              return GestureDetector(
                onTap: () => go(context, CategoryScreen(c.name)),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: C.line),
                  ),
                  child: Column(children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
                        child: SizedBox(
                          width: double.infinity,
                          child: PImg(c.img, fit: BoxFit.cover),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(c.name, style: ts(13, FontWeight.w800, C.ink)),
                    ),
                  ]),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

// ============================ قسم واحد ============================
class CategoryScreen extends StatefulWidget {
  final String cat;
  const CategoryScreen(this.cat, {super.key});
  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  int tab = 0;
  static const tabs = ['الكل', 'عروض', 'الأرخص'];

  @override
  Widget build(BuildContext context) {
    var list = productsOf(widget.cat);
    if (list.isEmpty) list = products;
    if (tab == 1) list = list.where((p) => p.hasOffer).toList();
    if (tab == 2) {
      list = [...list]..sort((a, b) => a.price.compareTo(b.price));
    }
    return Scaffold(
      body: Column(children: [
        TopBar(widget.cat),
        SizedBox(
          height: 46,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            itemCount: tabs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final on = i == tab;
              return GestureDetector(
                onTap: () => setState(() => tab = i),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: on ? C.blue : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: on ? C.blue : C.line),
                  ),
                  child: Text(tabs[i], style: ts(12, FontWeight.w700, on ? Colors.white : C.ink)),
                ),
              );
            },
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, cons) {
              final cols = (cons.maxWidth / 200).floor().clamp(2, 6);
              return GridView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.72,
                ),
                itemBuilder: (context, i) => ProductCard(list[i]),
              );
            },
          ),
        ),
      ]),
    );
  }
}

// ============================ تفاصيل منتج ============================
class ProductScreen extends StatefulWidget {
  final Product p;
  const ProductScreen(this.p, {super.key});
  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  int qty = 1;
  bool fav = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    return Scaffold(
      body: Column(children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              Stack(children: [
                SizedBox(
                  height: 290,
                  width: double.infinity,
                  child: PImg(p.img, fit: BoxFit.cover),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      child: Row(children: [
                        _circle(fav ? Icons.favorite : Icons.favorite_border, () => setState(() => fav = !fav),
                            color: fav ? C.red : C.ink),
                        const Spacer(),
                        _circle(Icons.arrow_forward, () => Navigator.of(context).maybePop()),
                      ]),
                    ),
                  ),
                ),
                if (p.hasOffer)
                  Positioned(bottom: 12, right: 16, child: OffBadge(p.off)),
              ]),
              Container(
                transform: Matrix4.translationValues(0, -18, 0),
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(p.name, style: ts(20, FontWeight.w900, C.ink))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(10)),
                      child: Text(p.unit, style: ts(11, FontWeight.w700, C.blue)),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    Stars(p.rating),
                    const SizedBox(width: 6),
                    Text('${p.rating}', style: ts(13, FontWeight.w800, C.ink)),
                    const SizedBox(width: 6),
                    Text('(${p.reviews} تقييم)', style: ts(11, FontWeight.w500, C.grey)),
                  ]),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(
                      child: Row(children: [
                        Text(money(p.price), style: ts(21, FontWeight.w900, C.blue)),
                        const SizedBox(width: 6),
                        if (p.hasOffer)
                          Flexible(
                            child: Text(money(p.oldPrice!),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: ts(11, FontWeight.w500, C.grey)
                                    .copyWith(decoration: TextDecoration.lineThrough)),
                          ),
                      ]),
                    ),
                    if (p.hasOffer) OffBadge(p.off),
                  ]),
                  const SizedBox(height: 16),
                  Text('الوصف', style: ts(14, FontWeight.w800, C.ink)),
                  const SizedBox(height: 6),
                  Text(p.desc, style: ts(13, FontWeight.w500, C.grey, h: 1.7)),
                  if (!p.stock) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: const Color(0xFFFFECEC), borderRadius: BorderRadius.circular(12)),
                      child: Row(children: [
                        const Icon(Icons.remove_shopping_cart_outlined, size: 18, color: C.red),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text('المنتج ده خلص مؤقتاً. ممكن تختار بديل من نفس القسم.',
                              style: ts(11, FontWeight.w700, C.red, h: 1.5)),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 14),
                    Text('بدائل مقترحة', style: ts(14, FontWeight.w800, C.ink)),
                    const SizedBox(height: 8),
                    ...substitutesFor(p).take(3).map((x) => _subRow(x)),
                  ],
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(14)),
                    child: Row(children: [
                      Expanded(child: Text('الكمية', style: ts(13, FontWeight.w700, C.ink))),
                      QtyStepper(
                        qty: qty,
                        size: 32,
                        onAdd: () => setState(() => qty++),
                        onSub: () => setState(() => qty > 1 ? qty-- : null),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  Row(children: [
                    _trust(Icons.local_shipping_outlined, 'توصيل سريع'),
                    const SizedBox(width: 10),
                    _trust(Icons.verified_outlined, 'جودة مضمونة'),
                    const SizedBox(width: 10),
                    _trust(Icons.payments_outlined, 'دفع عند الاستلام'),
                  ]),
                  Builder(builder: (context) {
                    final sim = productsOf(p.cat).where((x) => x.id != p.id).take(8).toList();
                    if (sim.isEmpty) return const SizedBox.shrink();
                    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const SizedBox(height: 22),
                      Text('منتجات مشابهة', style: ts(14, FontWeight.w800, C.ink)),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 226,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: sim.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 12),
                          itemBuilder: (c, i) => SizedBox(width: 150, child: ProductCard(sim[i])),
                        ),
                      ),
                      const SizedBox(height: 4),
                    ]);
                  }),
                ]),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 14, offset: const Offset(0, -3))],
          ),
          child: SafeArea(
            top: false,
            child: Row(children: [
              SizedBox(
                width: 88,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('الإجمالي', style: ts(9, FontWeight.w600, C.grey)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(money(p.price * qty), style: ts(16, FontWeight.w900, C.ink)),
                  ),
                ]),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: PrimaryBtn(p.stock ? 'أضف إلى السلة' : 'غير متوفر حالياً',
                    icon: p.stock ? Icons.shopping_basket_outlined : Icons.block,
                    onTap: p.stock ? () {
                  app.add(p, qty);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text('تم إضافة ${p.name} للسلة', style: ts(13, FontWeight.w700, Colors.white)),
                    duration: const Duration(seconds: 2),
                    behavior: SnackBarBehavior.floating,
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                    backgroundColor: C.ink,
                  ));
                    } : null),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _subRow(Product x) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: PImg(x.img, width: 44, height: 44, fit: BoxFit.cover),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(x.name, style: ts(12, FontWeight.w800, C.ink)),
            Text('${money(x.price)} / ${x.unit}', style: ts(10, FontWeight.w500, C.grey)),
          ]),
        ),
        GestureDetector(
          onTap: () => app.add(x),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(color: C.blue, borderRadius: BorderRadius.circular(9)),
            child: Text('بدّل', style: ts(10, FontWeight.w800, Colors.white)),
          ),
        ),
      ]),
    );
  }

  Widget _circle(IconData icon, VoidCallback onTap, {Color color = C.ink}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, size: 20, color: color),
      ),
    );
  }

  Widget _trust(IconData icon, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(border: Border.all(color: C.line), borderRadius: BorderRadius.circular(12)),
        child: Column(children: [
          Icon(icon, size: 18, color: C.blue),
          const SizedBox(height: 4),
          Text(label, textAlign: TextAlign.center, style: ts(9, FontWeight.w700, C.ink)),
        ]),
      ),
    );
  }
}

// ============================ السلة ============================
class CartScreen extends StatelessWidget {
  const CartScreen({super.key, this.showBack = false});
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: app,
      builder: (context, _) {
        final lines = app.lines;
        return Scaffold(
          body: Column(children: [
            if (showBack) const TopBar('سلة المشتريات'),
            Expanded(
              child: lines.isEmpty
                  ? _empty(context)
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                      children: [
                        if (!showBack) ...[
                          Text('سلة المشتريات', style: ts(20, FontWeight.w900, C.ink)),
                          const SizedBox(height: 4),
                          Text('${app.count} منتج في السلة', style: ts(12, FontWeight.w500, C.grey)),
                          const SizedBox(height: 14),
                        ],
                        ...lines.map((l) => _line(context, l)),
                        const SizedBox(height: 8),
                        _zoneCard(context),
                        const SizedBox(height: 10),
                        const CouponBox(),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: C.line),
                          ),
                          child: Column(children: [
                            _row('إجمالي المنتجات', money(app.subtotal)),
                            if (app.discount > 0) ...[
                              const SizedBox(height: 8),
                              _row('خصم ${app.coupon}', '-${money(app.discount)}'),
                            ],
                            const SizedBox(height: 8),
                            _row(
                              app.zone == null ? 'التوصيل' : 'التوصيل — ${app.zone!.name}',
                              app.zone == null ? 'اختار منطقتك' : money(app.zoneFee),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 10),
                              child: Divider(height: 1, color: C.line),
                            ),
                            Row(children: [
                              Text('الإجمالي', style: ts(14, FontWeight.w800, C.ink)),
                              const Spacer(),
                              Text(money(app.total), style: ts(18, FontWeight.w900, C.blue)),
                            ]),
                          ]),
                        ),
                      ],
                    ),
            ),
            if (lines.isNotEmpty)
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                color: Colors.white,
                child: SafeArea(
                  top: false,
                  child: GestureDetector(
                    onTap: () {
                      // مفيش طلب من غير منطقة: السعر بيختلف من منطقة للتانية.
                      if (app.zone == null) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text('اختار منطقة التوصيل الأول عشان نعرف نحسب السعر',
                              style: ts(12, FontWeight.w700, Colors.white)),
                          behavior: SnackBarBehavior.floating,
                          backgroundColor: C.ink,
                        ));
                        return;
                      }
                      go(context, const CheckoutScreen());
                    },
                    child: Container(
                      height: 54,
                      decoration: BoxDecoration(color: C.yellow, borderRadius: BorderRadius.circular(14)),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text('إتمام الطلب', style: ts(15, FontWeight.w900, C.ink)),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_back, size: 18, color: C.ink),
                      ]),
                    ),
                  ),
                ),
              ),
          ]),
        );
      },
    );
  }

  /// اختيار منطقة التوصيل. المناطق وأسعارها جاية من الداشبورد،
  /// والسعر اللي بيتحفظ على الطلب السيرفر هو اللي بيحسبه.
  Widget _zoneCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: C.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.location_on_outlined, size: 18, color: C.blue),
          const SizedBox(width: 6),
          Text('منطقة التوصيل', style: ts(13, FontWeight.w800, C.ink)),
          const Spacer(),
          if (app.zone != null) Text(money(app.zoneFee), style: ts(13, FontWeight.w900, C.blue)),
        ]),
        const SizedBox(height: 4),
        Text(
          app.zones.isEmpty
              ? 'مقدرناش نجيب مناطق التوصيل دلوقتي. حدّث الصفحة وحاول تاني.'
              : 'اختار منطقتك عشان سعر التوصيل يتحسب على الطلب.',
          style: ts(11, FontWeight.w500, C.grey, h: 1.6),
        ),
        if (app.zones.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final z in app.zones)
                GestureDetector(
                  onTap: () => app.setZone(z),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: app.zone?.name == z.name ? C.blue : C.bg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: app.zone?.name == z.name ? C.blue : C.line),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(z.name,
                          style: ts(12, FontWeight.w800, app.zone?.name == z.name ? Colors.white : C.ink)),
                      const SizedBox(width: 6),
                      Text('${z.fee} ج.م',
                          style: ts(11, FontWeight.w700,
                              app.zone?.name == z.name ? Colors.white70 : C.grey)),
                    ]),
                  ),
                ),
            ],
          ),
        ],
      ]),
    );
  }

  Widget _row(String a, String b) {
    return Row(children: [
      Text(a, style: ts(12, FontWeight.w600, C.grey)),
      const Spacer(),
      Text(b, style: ts(13, FontWeight.w800, C.ink)),
    ]);
  }

  Widget _empty(BuildContext context) {
    return Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          width: 92,
          height: 92,
          decoration: BoxDecoration(color: C.soft, shape: BoxShape.circle),
          child: const Icon(Icons.shopping_cart_outlined, size: 40, color: C.blue),
        ),
        const SizedBox(height: 14),
        Text('سلتك فاضية', style: ts(17, FontWeight.w800, C.ink)),
        const SizedBox(height: 4),
        Text('ابدأ التسوق وضيف اللي تحبه', style: ts(12, FontWeight.w500, C.grey)),
        const SizedBox(height: 18),
        SizedBox(
          width: 180,
          child: PrimaryBtn('تسوق دلوقتي', onTap: () => go(context, const CategoriesScreen())),
        ),
      ]),
    );
  }

  Widget _line(BuildContext context, CartLine l) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: C.line),
      ),
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: PImg(l.p.img, width: 62, height: 62, fit: BoxFit.cover),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.p.name, style: ts(13, FontWeight.w800, C.ink)),
            const SizedBox(height: 2),
            Text('${money(l.p.price)} / ${l.p.unit}', style: ts(11, FontWeight.w500, C.grey)),
            const SizedBox(height: 8),
            Row(children: [
              QtyStepper(
                qty: l.qty,
                onAdd: () => app.inc(l.p.id),
                onSub: () => app.dec(l.p.id),
              ),
              const Spacer(),
              Text(money(l.p.price * l.qty), style: ts(14, FontWeight.w800, C.blue)),
            ]),
          ]),
        ),
        const SizedBox(width: 4),
        GestureDetector(
          onTap: () => app.removeLine(l.p.id),
          child: const Padding(
            padding: EdgeInsets.all(4),
            child: Icon(Icons.delete_outline, size: 20, color: C.grey),
          ),
        ),
      ]),
    );
  }
}

// ============================ إتمام الطلب ============================
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  int step = 0;
  GeoPoint? _pending;
  final addr = TextEditingController();
  final nameC = TextEditingController();
  final phoneC = TextEditingController();

  @override
  void initState() {
    super.initState();
    addr.text = app.address;
    nameC.text = app.name ?? '';
    phoneC.text = app.phone ?? '';
  }

  @override
  void dispose() {
    addr.dispose();
    nameC.dispose();
    phoneC.dispose();
    super.dispose();
  }

  Widget _stepsRow() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Row(children: [
          _stepDot(0, 'العنوان'),
          _stepLine(0),
          _stepDot(1, 'الدفع'),
          _stepLine(1),
          _stepDot(2, 'التأكيد'),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: app,
      builder: (context, _) => Scaffold(
        body: Column(children: [
          const TopBar('إتمام الطلب'),
          if (!app.loggedIn)
            Expanded(
              child: Column(children: [
                _stepsRow(),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: C.line),
                            boxShadow: [
                              BoxShadow(color: C.ink.withOpacity(0.07), blurRadius: 18, offset: const Offset(0, 6)),
                            ],
                          ),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(color: C.blue.withOpacity(0.09), shape: BoxShape.circle),
                              child: const Icon(Icons.lock_outline, size: 30, color: C.blue),
                            ),
                            const SizedBox(height: 16),
                            Text('لازم تسجل دخول عشان تكمل الطلب',
                                textAlign: TextAlign.center, style: ts(16, FontWeight.w900, C.ink)),
                            const SizedBox(height: 8),
                            Text('التصفح والسلة مفتوحين لأي حد. الحساب مطلوب بس وقت الطلب.',
                                textAlign: TextAlign.center, style: ts(12, FontWeight.w500, C.grey, h: 1.7)),
                            const SizedBox(height: 22),
                            SizedBox(
                              width: double.infinity,
                              child: PrimaryBtn('تسجيل الدخول', icon: Icons.login,
                                  onTap: () => go(context, const LoginScreen())),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              height: 46,
                              child: OutlinedButton(
                                onPressed: () => go(context, const SignupScreen()),
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(color: C.blue.withOpacity(0.35)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                child: Text('مفيش حساب؟ اعمل حساب جديد', style: ts(12.5, FontWeight.w800, C.blue)),
                              ),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
              ]),
            )
          else ...[
          _stepsRow(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              children: [
                if (step == 0) _addressStep(),
                if (step == 1) _payStep(),
                if (step == 2) _confirmStep(),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            color: Colors.white,
            child: SafeArea(
              top: false,
              child: Row(children: [
                if (step > 0) ...[
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => step--),
                      child: Container(
                        height: 52,
                        decoration: BoxDecoration(
                          border: Border.all(color: C.line),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Center(child: Text('رجوع', style: ts(14, FontWeight.w800, C.ink))),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  flex: 2,
                  child: PrimaryBtn(
                    step == 2 ? 'تأكيد الطلب' : 'متابعة',
                    onTap: () async {
                      // لو العميل عمل حساب من نفس شاشة الطلب، الحقول دي بتفضل فاضية
                      // فبنرجع لاسم ورقم الحساب بدل ما نوقفه ومايقدرش يكمل.
                      final nm = nameC.text.trim().isEmpty ? (app.name ?? '').trim() : nameC.text.trim();
                      final ph = phoneC.text.trim().isEmpty
                          ? normalizePhone(app.phone ?? '')
                          : normalizePhone(phoneC.text);
                      if (step == 0) {
                        if (nm.isEmpty || ph.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text('اكتب الاسم ورقم الموبايل قبل ما تكمل',
                                style: ts(12, FontWeight.w700, Colors.white)),
                            behavior: SnackBarBehavior.floating,
                            backgroundColor: C.ink,
                          ));
                          return;
                        }
                      }
                      if (step == 0 && app.location == null) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text('حدد موقعك على الخريطة الأول',
                              style: ts(12, FontWeight.w700, Colors.white)),
                          behavior: SnackBarBehavior.floating,
                          backgroundColor: C.ink,
                        ));
                        return;
                      }
                      if (app.zone == null) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text('اختار منطقة التوصيل من السلة الأول',
                              style: ts(12, FontWeight.w700, Colors.white)),
                          behavior: SnackBarBehavior.floating,
                          backgroundColor: C.ink,
                        ));
                        return;
                      }
                      if (step < 2) {
                        setState(() => step++);
                      } else {
                        app.address = addr.text;
                        final o = await app.placeOrder(
                          customerName: nm,
                          customerPhone: ph,
                        );
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(builder: (_) => SuccessScreen(order: o)),
                        );
                      }
                    },
                  ),
                ),
              ]),
            ),
          ),
          ],
        ]),
      ),
    );
  }

  Widget _stepDot(int i, String label) {
    final done = step >= i;
    return Column(children: [
      Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: done ? C.blue : Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: done ? C.blue : C.line, width: 2),
        ),
        child: Center(
          child: step > i
              ? const Icon(Icons.check, size: 15, color: Colors.white)
              : Text('${i + 1}', style: ts(12, FontWeight.w800, done ? Colors.white : C.grey)),
        ),
      ),
      const SizedBox(height: 5),
      Text(label, style: ts(10, FontWeight.w700, done ? C.ink : C.grey)),
    ]);
  }

  Widget _stepLine(int i) {
    return Expanded(
      child: Container(
        height: 3,
        margin: const EdgeInsets.only(bottom: 20, left: 6, right: 6),
        decoration: BoxDecoration(
          color: step > i ? C.blue : C.line,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _card(String title, Widget child) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: C.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: ts(14, FontWeight.w800, C.ink)),
        const SizedBox(height: 12),
        child,
      ]),
    );
  }

  Widget _addressStep() {
    return Column(children: [
      _card('عنوان التوصيل', Column(children: [
        Row(children: [
          const Icon(Icons.person_outline, size: 18, color: C.blue),
          const SizedBox(width: 8),
          Text(app.name ?? '', style: ts(13, FontWeight.w800, C.ink)),
          const Spacer(),
          const Icon(Icons.call_outlined, size: 16, color: C.blue),
          const SizedBox(width: 6),
          Text(app.phone ?? '', style: ts(12.5, FontWeight.w700, C.ink)),
        ]),
        const SizedBox(height: 12),
        Field(hint: 'العنوان بالتفصيل', controller: addr),
        const SizedBox(height: 12),
        Row(children: [
          const Icon(Icons.location_on_outlined, size: 18, color: C.blue),
          const SizedBox(width: 6),
          Expanded(child: Text('هنتواصل معاك قبل التوصيل للتأكيد', style: ts(11, FontWeight.w500, C.grey))),
        ]),
      ])),
      const SizedBox(height: 12),
      _card('موقع التوصيل على الخريطة', Column(children: [
        MapPicker(
          initial: _pending ?? app.location ?? mapProvider.defaultPoint,
          confirmed: app.location != null,
          onChanged: (p) {
            app.setLocation(p);
            setState(() => _pending = p);
          },
        ),
        const SizedBox(height: 10),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            app.setLocation(_pending ?? app.location ?? mapProvider.defaultPoint);
            setState(() {});
          },
          child: Container(
            height: 46,
            width: double.infinity,
            decoration: BoxDecoration(
              color: app.location == null ? C.blue : C.soft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                app.location == null ? 'تأكيد الموقع ده' : 'تم تأكيد الموقع — اضغط للتحديث',
                style: ts(12, FontWeight.w800, app.location == null ? Colors.white : C.blue),
              ),
            ),
          ),
        ),
        if (app.location == null) ...[
          const SizedBox(height: 8),
          Row(children: [
            const Icon(Icons.error_outline, size: 14, color: C.red),
            const SizedBox(width: 5),
            Expanded(
              child: Text('لازم تحدد موقعك على الخريطة قبل ما تكمل الطلب',
                  style: ts(10, FontWeight.w700, C.red)),
            ),
          ]),
        ] else ...[
          const SizedBox(height: 8),
          Row(children: [
            const Icon(Icons.check_circle, size: 14, color: Color(0xFF1E9E5A)),
            const SizedBox(width: 5),
            Expanded(
              child: Text('الموقع محفوظ للطلب: ${app.location!.label}',
                  style: ts(10, FontWeight.w600, C.grey)),
            ),
          ]),
        ],
      ])),
      const SizedBox(height: 12),
      _card('وقت التوصيل', Row(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(10)),
          child: Text('في أقرب وقت (٣٠-٦٠ دقيقة)', style: ts(11, FontWeight.w700, C.blue)),
        ),
      ])),
    ]);
  }

  Widget _payStep() {
    return Column(children: [
      _card('طريقة الدفع', Column(children: [
        _payOption('cash', Icons.payments_outlined, 'الدفع عند الاستلام', 'تدفع كاش للمندوب'),
      ])),
      const SizedBox(height: 12),
      _card('ملخص الطلب', Column(children: [
        ...app.lines.map((l) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Text('${l.qty}x', style: ts(12, FontWeight.w800, C.blue)),
                const SizedBox(width: 6),
                Expanded(child: Text(l.p.name, style: ts(12, FontWeight.w600, C.ink))),
                Text(money(l.p.price * l.qty), style: ts(12, FontWeight.w700, C.ink)),
              ]),
            )),
        const Divider(height: 20, color: C.line),
        if (app.discount > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Text('خصم ${app.coupon}', style: ts(12, FontWeight.w600, C.grey)),
              const Spacer(),
              Text('-${money(app.discount)}', style: ts(12, FontWeight.w700, C.ink)),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Text(app.zone == null ? 'التوصيل' : 'التوصيل — ${app.zone!.name}',
                style: ts(12, FontWeight.w600, C.grey)),
            const Spacer(),
            Text(app.zone == null ? 'اختار منطقتك' : money(app.zoneFee),
                style: ts(12, FontWeight.w700, app.zone == null ? C.red : C.ink)),
          ]),
        ),
        Row(children: [
          Text('الإجمالي', style: ts(14, FontWeight.w800, C.ink)),
          const Spacer(),
          Text(money(app.total), style: ts(17, FontWeight.w900, C.blue)),
        ]),
      ])),
    ]);
  }

  Widget _payOption(String key, IconData icon, String title, String sub) {
    final on = app.payment == key;
    return GestureDetector(
      onTap: () => setState(() => app.payment = key),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: on ? C.soft : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: on ? C.blue : C.line, width: on ? 1.5 : 1),
        ),
        child: Row(children: [
          Icon(icon, size: 20, color: on ? C.blue : C.grey),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: ts(13, FontWeight.w800, C.ink)),
              const SizedBox(height: 2),
              Text(sub, style: ts(10, FontWeight.w500, C.grey)),
            ]),
          ),
          Icon(on ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              size: 20, color: on ? C.blue : C.grey),
        ]),
      ),
    );
  }

  Widget _confirmStep() {
    return Column(children: [
      _card('العنوان', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(app.name ?? 'عميل', style: ts(13, FontWeight.w800, C.ink)),
        const SizedBox(height: 4),
        Text(addr.text, style: ts(12, FontWeight.w500, C.grey, h: 1.6)),
        if (app.location != null) ...[
          const SizedBox(height: 6),
          Row(children: [
            const Icon(Icons.location_on, size: 14, color: C.blue),
            const SizedBox(width: 4),
            Text('موقع محدد على الخريطة: ${app.location!.label}',
                style: ts(10, FontWeight.w600, C.blue)),
          ]),
        ],
      ])),
      const SizedBox(height: 12),
      _card('التوصيل', Row(children: [
        const Icon(Icons.location_on_outlined, size: 18, color: C.blue),
        const SizedBox(width: 8),
        Text(app.zone == null ? 'لسه مفيش منطقة مختارة' : app.zone!.name,
            style: ts(13, FontWeight.w800, C.ink)),
        const Spacer(),
        Text(app.zone == null ? '—' : money(app.zoneFee),
            style: ts(13, FontWeight.w800, app.zone == null ? C.red : C.blue)),
      ])),
      const SizedBox(height: 12),
      _card('الدفع', Text(app.payment == 'cash' ? 'الدفع عند الاستلام' : 'بطاقة / محفظة',
          style: ts(13, FontWeight.w700, C.ink))),
      const SizedBox(height: 12),
      _card('الأصناف', Column(children: [
        ...app.lines.map((l) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Text('${l.qty}x', style: ts(12, FontWeight.w800, C.blue)),
                const SizedBox(width: 6),
                Expanded(child: Text(l.p.name, style: ts(12, FontWeight.w600, C.ink))),
                Text(money(l.p.price * l.qty), style: ts(12, FontWeight.w700, C.ink)),
              ]),
            )),
        const Divider(height: 20, color: C.line),
        if (app.discount > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Text('خصم ${app.coupon}', style: ts(12, FontWeight.w600, C.grey)),
              const Spacer(),
              Text('-${money(app.discount)}', style: ts(12, FontWeight.w700, C.ink)),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Text(app.zone == null ? 'التوصيل' : 'التوصيل — ${app.zone!.name}',
                style: ts(12, FontWeight.w600, C.grey)),
            const Spacer(),
            Text(app.zone == null ? 'اختار منطقتك' : money(app.zoneFee),
                style: ts(12, FontWeight.w700, app.zone == null ? C.red : C.ink)),
          ]),
        ),
        Row(children: [
          Text('الإجمالي', style: ts(14, FontWeight.w800, C.ink)),
          const Spacer(),
          Text(money(app.total), style: ts(17, FontWeight.w900, C.blue)),
        ]),
      ])),
    ]);
  }
}

class SuccessScreen extends StatelessWidget {
  final Order order;
  const SuccessScreen({super.key, required this.order});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              width: 100,
              height: 100,
              decoration: const BoxDecoration(color: C.soft, shape: BoxShape.circle),
              child: const Icon(Icons.check_circle, size: 58, color: C.blue),
            ),
            const SizedBox(height: 18),
            Text('تم استلام طلبك', style: ts(21, FontWeight.w900, C.ink)),
            const SizedBox(height: 6),
            Text('طلب رقم \u2066${order.no}\u2069', style: ts(14, FontWeight.w700, C.blue)),
            const SizedBox(height: 4),
            Text('هنتواصل معاك لتأكيد التوصيل', style: ts(12, FontWeight.w500, C.grey)),
            if (!order.savedToServer) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(10)),
                child: Text('الطلب متسجل على جهازك بس، النت قطع قبل ما يوصل للسيرفر',
                    textAlign: TextAlign.center, style: ts(11, FontWeight.w600, C.grey)),
              ),
            ],
            const SizedBox(height: 24),
            PrimaryBtn('متابعة الطلب', onTap: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => OrderTrackingScreen(order)),
              );
            }),
          ]),
        ),
      ),
    );
  }
}

// ============================ طلباتي ============================
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});
  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  int tab = 0;
  static const tabs = ['الكل', 'قيد التوصيل', 'تم التوصيل'];

  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    // سجل الطلبات من السيرفر: عشان «طلباتي» تفضل موجودة بعد إعادة تحميل الصفحة.
    if (app.loggedIn) app.loadServerOrders();
    // تحديث تلقائي كل ٢٠ ثانية: حالة الطلب تتغيّر من لوحة التحكم وتظهر هنا
    // من غير ما العميل يعمل تحديث للصفحة.
    _refresh = Timer.periodic(const Duration(seconds: 20), (_) {
      if (app.loggedIn) app.loadServerOrders();
    });
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  /// طلبات السيرفر الأول، وبعدها أي طلب اتعمل على الجهاز ولسه مجاش في السيرفر.
  List<Order> _merged() {
    if (!app.loggedIn) return app.orders;
    final seen = app.serverOrders.map((o) => o.no).toSet();
    return [
      ...app.serverOrders,
      ...app.orders.where((o) => !seen.contains(o.no)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: app,
      builder: (context, _) {
        var list = _merged();
        if (tab == 1) list = list.where((o) => o.status != 'تم التوصيل').toList();
        if (tab == 2) list = list.where((o) => o.status == 'تم التوصيل').toList();
        return Scaffold(
          body: Column(children: [
            const TopBar('طلباتي'),
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                itemCount: tabs.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final on = i == tab;
                  return GestureDetector(
                    onTap: () => setState(() => tab = i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                      decoration: BoxDecoration(
                        color: on ? C.blue : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: on ? C.blue : C.line),
                      ),
                      child: Text(tabs[i], style: ts(12, FontWeight.w700, on ? Colors.white : C.ink)),
                    ),
                  );
                },
              ),
            ),
            Expanded(
              child: list.isEmpty
                  ? Center(child: Text('مفيش طلبات هنا', style: ts(14, FontWeight.w700, C.grey)))
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: list.length,
                      itemBuilder: (context, i) => _orderCard(list[i]),
                    ),
            ),
          ]),
        );
      },
    );
  }

  Widget _orderCard(Order o) {
    final pending = o.status != 'تم التوصيل';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
              color: pending ? const Color(0xFFFFF4D6) : const Color(0xFFE7F8EE),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(children: [
              Icon(pending ? Icons.local_shipping_outlined : Icons.check_circle_outline,
                  size: 13, color: pending ? const Color(0xFFB07A00) : const Color(0xFF1E9E5A)),
              const SizedBox(width: 4),
              Text(o.status,
                  style: ts(10, FontWeight.w800, pending ? const Color(0xFFB07A00) : const Color(0xFF1E9E5A))),
            ]),
          ),
          const Spacer(),
          Text('\u2066#${o.no}\u2069', style: ts(13, FontWeight.w900, C.ink)),
        ]),
        const SizedBox(height: 4),
        Text(o.date, style: ts(11, FontWeight.w500, C.grey)),
        const SizedBox(height: 12),
        Row(children: [
          ...o.lines.take(3).map((l) => Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: PImg(l.p.img, width: 44, height: 44, fit: BoxFit.cover),
                ),
              )),
          const Spacer(),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${o.count} منتج', style: ts(10, FontWeight.w500, C.grey)),
            Text(money(o.total), style: ts(15, FontWeight.w900, C.blue)),
          ]),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: GestureDetector(
              onTap: () {
                app.reorder(o);
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text('رجّعنا الطلب للسلة', style: ts(12, FontWeight.w700, Colors.white)),
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: C.ink,
                ));
              },
              child: Container(
                height: 40,
                decoration: BoxDecoration(border: Border.all(color: C.line), borderRadius: BorderRadius.circular(12)),
                child: Center(child: Text('إعادة الطلب', style: ts(12, FontWeight.w800, C.ink))),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              onTap: () => go(context, OrderTrackingScreen(o)),
              child: Container(
                height: 40,
                decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(12)),
                child: Center(child: Text('تتبع الطلب', style: ts(12, FontWeight.w800, C.blue))),
              ),
            ),
          ),
        ]),
      ]),
    );
  }
}

// ============================ الدعم ============================
class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  static const String _supportEmail = 'info@hyperhome-eg.com';
  static const String _supportPhone = '+201014224165';
  static const String _whatsappNumber = '201014224165';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        const TopBar('الدعم والمساعدة'),
        Expanded(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [C.blue, C.blue2]),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('محتاج مساعدة؟', style: ts(17, FontWeight.w900, Colors.white)),
                const SizedBox(height: 6),
                Text('فريق هايبر هوم معاك من ٩ صباحاً لـ ١١ مساءً.',
                    style: ts(12, FontWeight.w600, Colors.white70, h: 1.6)),
              ]),
            ),
            const SizedBox(height: 14),
            _emailTile(context),
            _tile(Icons.call_outlined, 'اتصل بالدعم', '0101 422 4165', onTap: _call),
            _tile(Icons.chat_bubble_outline, 'واتساب', '0101 422 4165', onTap: _whatsapp),
            _tile(Icons.question_answer_outlined, 'الأسئلة الشائعة', 'التوصيل، الدفع، الإرجاع',
                onTap: () => go(context, const FaqScreen())),
            _tile(Icons.report_gmailerrorred, 'شكوى على طلب', 'هنرد عليك بالإيميل',
                onTap: () => _complain(context)),
          ]),
        ),
      ]),
    );
  }

  Future<void> _call() async {
    try {
      await launchUrl(Uri(scheme: 'tel', path: _supportPhone), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _whatsapp() async {
    try {
      await launchUrl(Uri.parse('https://wa.me/$_whatsappNumber'), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _openEmail() async {
    try {
      await launchUrl(Uri(scheme: 'mailto', path: _supportEmail), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  /// شكوى: بنختار الطلب الأول (لو عنده طلبات)، وبعدها بنفتح الإيميل برقم الطلب مكتوب فيه.
  Future<void> _complain(BuildContext context) async {
    final orders = app.serverOrders;
    var orderNo = '';
    if (orders.isNotEmpty) {
      final picked = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text('شكوى على أنهي طلب؟', style: ts(14, FontWeight.w900, C.ink)),
          children: [
            ...orders.take(6).map((o) => SimpleDialogOption(
                  onPressed: () => Navigator.pop(ctx, 'HH-${o.no}'),
                  child: Text('HH-${o.no} · ${o.date}', style: ts(13, FontWeight.w700, C.ink)),
                )),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, ''),
              child: Text('مش طلب معين', style: ts(12, FontWeight.w600, C.grey)),
            ),
          ],
        ),
      );
      if (picked == null) return; // قفل النافذة من غير ما يختار
      orderNo = picked;
    }
    final subject = orderNo.isEmpty ? 'شكوى على طلب' : 'شكوى على الطلب $orderNo';
    final body = orderNo.isEmpty ? 'اكتب المشكلة هنا:\n' : 'رقم الطلب: $orderNo\n\nاكتب المشكلة هنا:\n';
    try {
      await launchUrl(
        Uri(scheme: 'mailto', path: _supportEmail, queryParameters: {'subject': subject, 'body': body}),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
  }

  Widget _emailTile(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: C.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _openEmail,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.mail_outline, size: 20, color: C.blue),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('الإيميل', style: ts(13, FontWeight.w800, C.ink)),
                const SizedBox(height: 2),
                Text(_supportEmail, style: ts(10, FontWeight.w500, C.grey)),
              ]),
            ),
            GestureDetector(
              onTap: () async {
                await Clipboard.setData(const ClipboardData(text: _supportEmail));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text('تم نسخ الإيميل', style: ts(12, FontWeight.w700, Colors.white)),
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: C.ink,
                ));
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(10)),
                child: Row(children: [
                  const Icon(Icons.copy_rounded, size: 14, color: C.blue),
                  const SizedBox(width: 4),
                  Text('نسخ', style: ts(10.5, FontWeight.w800, C.blue)),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _tile(IconData icon, String title, String sub, {VoidCallback? onTap}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: C.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, size: 20, color: C.blue),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: ts(13, FontWeight.w800, C.ink)),
                const SizedBox(height: 2),
                Text(sub, style: ts(10, FontWeight.w500, C.grey)),
              ]),
            ),
            const Icon(Icons.chevron_left, size: 18, color: C.grey),
          ]),
        ),
      ),
    );
  }
}

// ============================ الأسئلة الشائعة ============================
class FaqScreen extends StatelessWidget {
  const FaqScreen({super.key});

  static const List<List<String>> _qa = [
    [
      'التوصيل بيوصل فين؟',
      'بنوصل لحد باب البيت في ببا والمناطق اللي بنغطيها في بني سويف. لو منطقتك مش ظاهرة، اكتب لنا على الإيميل وهنقولك نوصلها ولا لأ.'
    ],
    [
      'الدفع إزاي؟',
      'الدفع عند الاستلام. مفيش دفع أونلاين ومفيش رسوم مخفية، وبتدفع للمندوب لما الطلب يوصلك.'
    ],
    [
      'أعدّل أو ألغي طلبي؟',
      'ابعت لنا على info@hyperhome-eg.com واكتب رقم الطلب، وهنعدّله لو لسه ما خرجش للتوصيل.'
    ],
    [
      'منتج ناقص أو مش زي الصورة؟',
      'ابعت لنا في نفس اليوم على الإيميل برقم الطلب وصورة للمنتج، وهنشوفها ونرجعلك.'
    ],
    [
      'أضيف أكتر من عنوان؟',
      'من «حسابي» ← «عناوين التوصيل» تقدر تضيف عنوان وتحفظه، وتختار العنوان في كل طلب.'
    ],
    [
      'نسيت كلمة السر؟',
      'من شاشة الدخول فيه «نسيت كلمة السر»، بيجيلك كود من المتجر وتعمل بيه كلمة سر جديدة.'
    ],
    [
      'بحذف حسابي إزاي؟',
      'من «حسابي» ← «حذف حسابي نهائياً». بيتشال اسمك ورقمك وعناوينك، والطلبات القديمة تفضل في السجلات من غير بياناتك.'
    ],
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        const TopBar('الأسئلة الشائعة'),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: _qa.length + 1,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              if (i == _qa.length) {
                return TextButton(
                  onPressed: () async {
                    try {
                      await launchUrl(Uri(scheme: 'mailto', path: 'info@hyperhome-eg.com'),
                          mode: LaunchMode.externalApplication);
                    } catch (_) {}
                  },
                  child: Text('لسه عندك سؤال؟ كلمنا على info@hyperhome-eg.com',
                      style: ts(12, FontWeight.w800, C.blue)),
                );
              }
              final qa = _qa[i];
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: C.line),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(qa[0], style: ts(13, FontWeight.w800, C.ink)),
                  const SizedBox(height: 6),
                  Text(qa[1], style: ts(11.5, FontWeight.w500, C.grey, h: 1.7)),
                ]),
              );
            },
          ),
        ),
      ]),
    );
  }
}

// ============================ حسابي ============================
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: app,
      builder: (context, _) => Scaffold(
        body: Column(children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [C.navy, C.blue], begin: Alignment.topCenter, end: Alignment.bottomCenter),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
            ),
            child: SafeArea(
              bottom: false,
              child: Column(children: [
                const SizedBox(height: 6),
                SizedBox(height: 52, child: Image.asset(Img.logo, fit: BoxFit.contain)),
                const SizedBox(height: 12),
                Row(children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.16), shape: BoxShape.circle),
                    child: const Icon(Icons.person, color: Colors.white, size: 30),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(app.loggedIn ? 'أهلاً يا ${app.name}' : 'أهلاً بك في هايبر هوم',
                          style: ts(15, FontWeight.w900, Colors.white)),
                      const SizedBox(height: 3),
                      Text(app.loggedIn ? (app.phone ?? '') : 'سجل دخولك لمتابعة طلباتك',
                          style: ts(11, FontWeight.w600, Colors.white70)),
                    ]),
                  ),
                  if (app.loggedIn)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                      decoration: BoxDecoration(color: C.yellow, borderRadius: BorderRadius.circular(20)),
                      child: Text('مميز', style: ts(10, FontWeight.w800, C.ink)),
                    ),
                ]),
              ]),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (!app.loggedIn) _loginCard(),
                const SizedBox(height: 6),
                _row(Icons.receipt_long_outlined, 'طلباتي',
                    '${app.loggedIn && app.serverOrders.isNotEmpty ? app.serverOrders.length : app.orders.length} طلب',
                    onTap: () => go(context, const OrdersScreen())),
                _row(Icons.stars_outlined, 'نقاطي', '${app.points} نقطة',
                    onTap: () => go(context, const CouponsScreen())),
                _row(Icons.local_offer_outlined, 'الكوبونات والعروض', '${coupons.length} كوبون',
                    onTap: () => go(context, const CouponsScreen())),
                _row(Icons.delivery_dining, 'دخول المندوبين', 'لو انت مندوب',
                    onTap: () => launchUrl(Uri.parse('https://hyperhome-eg.com/?app=courier'),
                        mode: LaunchMode.externalApplication)),
                _row(Icons.location_on_outlined, 'عناوين التوصيل',
                    app.addresses.isEmpty ? 'بني سويف' : '${app.addresses.length} عنوان',
                    onTap: () => go(context, const AddressesScreen())),
                _row(Icons.headset_mic_outlined, 'الدعم والمساعدة', '',
                    onTap: () => go(context, const SupportScreen())),
                _row(Icons.info_outline, 'عن التطبيق', 'v1.1',
                    onTap: () => showDialog<void>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text('هايبر هوم', style: ts(15, FontWeight.w900, C.ink)),
                            content: Text(
                              'سوبر ماركت أونلاين في بني سويف.\nتوصيل لكل المناطق، والدفع عند الاستلام.',
                              style: ts(12.5, FontWeight.w600, C.grey, h: 1.8),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => launchUrl(Uri.parse('https://hyperhome-eg.com/privacy'),
                                    mode: LaunchMode.externalApplication),
                                child: Text('سياسة الخصوصية', style: ts(12, FontWeight.w800, C.blue)),
                              ),
                              TextButton(onPressed: () => Navigator.pop(ctx), child: Text('تمام', style: ts(12, FontWeight.w800, C.blue))),
                            ],
                          ),
                        )),
                if (app.loggedIn) ...[
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: () => _confirmDelete(context),
                    child: Container(
                      height: 50,
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFFFC9C9)),
                      ),
                      child: Center(
                        child: Text('حذف حسابي نهائياً', style: ts(14, FontWeight.w800, C.red)),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => app.logout(),
                    child: Container(
                      height: 50,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFECEC),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Center(
                        child: Text('تسجيل الخروج', style: ts(14, FontWeight.w800, C.red)),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  /// تأكيد حذف الحساب: كلمة السر + تحذير إن الخطوة مش بترجع.
  Future<void> _confirmDelete(BuildContext context) async {
    final passC = TextEditingController();
    String? error;
    var busy = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: Text('حذف الحساب', style: ts(15, FontWeight.w900, C.ink)),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('هيتشال اسمك ورقمك وعناوينك نهائياً، والطلبات القديمة تفضل في السجلات من غير بياناتك. الخطوة دي مش ممكن ترجع فيها.',
                style: ts(12, FontWeight.w600, C.grey, h: 1.7)),
            const SizedBox(height: 12),
            TextField(
              controller: passC,
              obscureText: true,
              decoration: const InputDecoration(hintText: 'اكتب كلمة السر للتأكيد', border: OutlineInputBorder()),
            ),
            if (error != null) ...[
              const SizedBox(height: 8),
              Text(error!, style: ts(11.5, FontWeight.w700, C.red)),
            ],
          ]),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(ctx),
              child: Text('إلغاء', style: ts(12, FontWeight.w800, C.grey)),
            ),
            TextButton(
              onPressed: busy
                  ? null
                  : () async {
                      setSt(() { busy = true; error = null; });
                      final err = await app.deleteAccount(passC.text);
                      if (!ctx.mounted) return;
                      if (err != null) {
                        setSt(() { busy = false; error = err; });
                      } else {
                        Navigator.pop(ctx);
                      }
                    },
              child: Text(busy ? '...' : 'حذف نهائي', style: ts(12, FontWeight.w800, C.red)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _loginCard() {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: C.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('حسابك', style: ts(15, FontWeight.w900, C.ink)),
        const SizedBox(height: 4),
        Text('سجل دخولك عشان تتابع طلباتك ونقاطك. الطلب نفسه ممكن يتم برقم موبايل بس، من غير حساب.',
            style: ts(10, FontWeight.w500, C.grey, h: 1.6)),
        const SizedBox(height: 12),
        PrimaryBtn('تسجيل الدخول', icon: Icons.login, onTap: () => go(context, const LoginScreen())),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () => go(context, const SignupScreen()),
          child: Container(
            height: 50,
            decoration: BoxDecoration(border: Border.all(color: C.line), borderRadius: BorderRadius.circular(14)),
            child: Center(child: Text('إنشاء حساب جديد', style: ts(14, FontWeight.w800, C.ink))),
          ),
        ),
      ]),
    );
  }

  Widget _row(IconData icon, String title, String sub, {VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: C.line),
      ),
      child: Row(children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(11)),
          child: Icon(icon, size: 18, color: C.blue),
        ),
        const SizedBox(width: 11),
        Expanded(child: Text(title, style: ts(13, FontWeight.w700, C.ink))),
        if (sub.isNotEmpty) Text(sub, style: ts(11, FontWeight.w600, C.grey)),
        const SizedBox(width: 4),
        const Icon(Icons.chevron_left, size: 17, color: C.grey),
      ]),
      ),
    );
  }
}

// ============================ تسجيل الدخول / حساب جديد ============================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final phoneC = TextEditingController();
  final passC = TextEditingController();
  bool busy = false;
  String? err;

  @override
  void dispose() {
    phoneC.dispose();
    passC.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final p = normalizePhone(phoneC.text);
    final w = passC.text;
    if (p.length < 8) {
      setState(() => err = 'اكتب رقم موبايل صحيح');
      return;
    }
    if (w.length < 6) {
      setState(() => err = 'اكتب كلمة السر (6 حروف أو أرقام على الأقل)');
      return;
    }
    setState(() {
      busy = true;
      err = null;
    });
    final problem = await app.signInServer(p, w);
    if (!mounted) return;
    setState(() => busy = false);
    if (problem == null) {
      Navigator.of(context).pop();
    } else {
      setState(() => err = problem);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        const TopBar('تسجيل الدخول'),
        Expanded(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            SizedBox(height: 70, child: Image.asset(Img.logo, fit: BoxFit.contain)),
            const SizedBox(height: 18),
            Text('أهلاً بيك تاني', textAlign: TextAlign.center, style: ts(19, FontWeight.w900, C.ink)),
            const SizedBox(height: 4),
            Text('اكتب رقم الموبايل وكلمة السر بتوعك', textAlign: TextAlign.center, style: ts(11, FontWeight.w500, C.grey)),
            const SizedBox(height: 20),
            Field(hint: 'رقم الموبايل', controller: phoneC, type: TextInputType.phone),
            const SizedBox(height: 10),
            Field(hint: 'كلمة السر', controller: passC, obscure: true),
            if (err != null) ...[
              const SizedBox(height: 8),
              Text(err!, style: ts(11, FontWeight.w700, C.red)),
            ],
            const SizedBox(height: 16),
            PrimaryBtn(busy ? 'لحظة...' : 'دخول', icon: Icons.login, onTap: busy ? null : _submit),
            const SizedBox(height: 12),
            Center(
              child: GestureDetector(
                onTap: () => go(context, const SignupScreen()),
                child: Text('مفيش حساب؟ اعمل حساب جديد', style: ts(12, FontWeight.w800, C.blue)),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: GestureDetector(
                onTap: () => go(context, const ResetPasswordScreen()),
                child: Text('نسيت كلمة السر؟', style: ts(12, FontWeight.w700, C.grey)),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}


/// استرجاع كلمة السر بكود من المتجر: الرقم + الكود + كلمة سر جديدة.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});
  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final phoneC = TextEditingController();
  final codeC = TextEditingController();
  final passC = TextEditingController();
  bool busy = false;
  String? err;
  String? done;

  @override
  void dispose() {
    phoneC.dispose();
    codeC.dispose();
    passC.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final p = normalizePhone(phoneC.text);
    final c = normalizeDigits(codeC.text).trim();
    final w = passC.text;
    if (p.length < 8) {
      setState(() => err = 'اكتب رقم موبايل صحيح');
      return;
    }
    if (c.length < 4) {
      setState(() => err = 'اكتب الكود اللي المتجر قالك عليه');
      return;
    }
    if (w.length < 6) {
      setState(() => err = 'كلمة السر 6 حروف أو أرقام على الأقل');
      return;
    }
    setState(() {
      busy = true;
      err = null;
      done = null;
    });
    final r = await customerApi.resetWithCode(phone: p, code: c, newPassword: w);
    if (!mounted) return;
    setState(() => busy = false);
    if (r['ok'] == true) {
      setState(() => done = 'تم تغيير كلمة السر. ارجع وادخل بكلمة السر الجديدة.');
    } else {
      setState(() => err = (r['error'] ?? 'مقدرتش أغيّر كلمة السر').toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        const TopBar('نسيت كلمة السر'),
        Expanded(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            const SizedBox(height: 30),
            Text('كلم المتجر وهو هيطلعلك كود', textAlign: TextAlign.center, style: ts(19, FontWeight.w900, C.ink)),
            const SizedBox(height: 4),
            Text('الكود بيشتغل مرة واحدة وبينتهي بعد نص ساعة',
                textAlign: TextAlign.center, style: ts(11, FontWeight.w500, C.grey)),
            const SizedBox(height: 20),
            Field(hint: 'رقم الموبايل', controller: phoneC, type: TextInputType.phone),
            const SizedBox(height: 10),
            Field(hint: 'الكود (6 أرقام)', controller: codeC, type: TextInputType.number),
            const SizedBox(height: 10),
            Field(hint: 'كلمة السر الجديدة', controller: passC, obscure: true),
            if (err != null) ...[
              const SizedBox(height: 8),
              Text(err!, style: ts(11, FontWeight.w700, C.red)),
            ],
            if (done != null) ...[
              const SizedBox(height: 8),
              Text(done!, style: ts(11, FontWeight.w700, const Color(0xFF1E9E5A))),
            ],
            const SizedBox(height: 16),
            PrimaryBtn(busy ? 'لحظة...' : 'تغيير كلمة السر', icon: Icons.lock_reset, onTap: busy ? null : _submit),
          ]),
        ),
      ]),
    );
  }
}

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});
  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final nameC = TextEditingController();
  final phoneC = TextEditingController();
  final passC = TextEditingController();
  bool busy = false;
  String? err;

  @override
  void dispose() {
    nameC.dispose();
    phoneC.dispose();
    passC.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final n = nameC.text.trim();
    final p = normalizePhone(phoneC.text);
    final w = passC.text;
    if (n.length < 3) {
      setState(() => err = 'اكتب اسمك');
      return;
    }
    if (p.length < 8) {
      setState(() => err = 'اكتب رقم موبايل صحيح');
      return;
    }
    if (w.length < 6) {
      setState(() => err = 'كلمة السر لازم 6 حروف أو أرقام على الأقل');
      return;
    }
    setState(() {
      busy = true;
      err = null;
    });
    final problem = await app.signUpServer(n, p, w);
    if (!mounted) return;
    setState(() => busy = false);
    if (problem == null) {
      Navigator.of(context).pop();
    } else {
      setState(() => err = problem);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        const TopBar('إنشاء حساب'),
        Expanded(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [C.blue, C.blue2]),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('حساب جديد في هايبر هوم', style: ts(16, FontWeight.w900, Colors.white)),
                const SizedBox(height: 6),
                Text('الاسم ورقم الموبايل وكلمة سر. تقدر تكمل الطلب من غير حساب كمان.',
                    style: ts(11, FontWeight.w600, Colors.white70, h: 1.6)),
              ]),
            ),
            const SizedBox(height: 16),
            Text('الاسم', style: ts(12, FontWeight.w800, C.ink)),
            const SizedBox(height: 6),
            Field(hint: 'اسمك الكامل', controller: nameC),
            const SizedBox(height: 14),
            Text('رقم الموبايل', style: ts(12, FontWeight.w800, C.ink)),
            const SizedBox(height: 6),
            Field(hint: '01xxxxxxxxx', controller: phoneC, type: TextInputType.phone),
            const SizedBox(height: 14),
            Text('كلمة السر', style: ts(12, FontWeight.w800, C.ink)),
            const SizedBox(height: 6),
            Field(hint: '6 حروف أو أرقام على الأقل', controller: passC, obscure: true),
            if (err != null) ...[
              const SizedBox(height: 8),
              Text(err!, style: ts(11, FontWeight.w700, C.red)),
            ],
            const SizedBox(height: 18),
            PrimaryBtn(busy ? 'لحظة...' : 'إنشاء الحساب', icon: Icons.person_add_alt, onTap: busy ? null : _submit),
            const SizedBox(height: 10),
            Text('بالضغط على إنشاء الحساب انت موافق على شروط الاستخدام.',
                textAlign: TextAlign.center, style: ts(9, FontWeight.w500, C.grey)),
          ]),
        ),
      ]),
    );
  }
}


// ============================ عناوين التوصيل ============================
class AddressesScreen extends StatefulWidget {
  const AddressesScreen({super.key});
  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends State<AddressesScreen> {
  bool busy = false;

  Future<void> _add() async {
    final c = TextEditingController();
    final l = TextEditingController(text: 'المنزل');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('عنوان جديد', style: ts(15, FontWeight.w900, C.ink)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Field(hint: 'العنوان بالتفصيل', controller: c),
          const SizedBox(height: 10),
          Field(hint: 'الاسم (المنزل / الشغل)', controller: l),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('إلغاء', style: ts(12, FontWeight.w700, C.grey))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('حفظ', style: ts(12, FontWeight.w800, C.blue))),
        ],
      ),
    );
    if (ok != true) return;
    if (c.text.trim().length < 4) return;
    setState(() => busy = true);
    await app.addAddress(c.text.trim(), label: l.text.trim().isEmpty ? 'المنزل' : l.text.trim());
    if (!mounted) return;
    setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        const TopBar('عناوين التوصيل'),
        Expanded(
          child: AnimatedBuilder(
            animation: app,
            builder: (context, _) {
              if (!app.loggedIn) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text('ادخل بحسابك عشان نحفظ عناوينك',
                          textAlign: TextAlign.center, style: ts(14, FontWeight.w700, C.ink)),
                      const SizedBox(height: 12),
                      PrimaryBtn('تسجيل الدخول', icon: Icons.login,
                          onTap: () => go(context, const LoginScreen())),
                    ]),
                  ),
                );
              }
              return ListView(padding: const EdgeInsets.all(16), children: [
                if (app.addresses.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text('مفيش عناوين محفوظة لسه. ضيف عنوانك الأول.',
                        textAlign: TextAlign.center, style: ts(12, FontWeight.w600, C.grey)),
                  ),
                ...app.addresses.map((a) => Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: a.isDefault ? C.blue : C.line),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(10)),
                            child: Icon(a.isDefault ? Icons.home : Icons.location_on_outlined,
                                size: 17, color: C.blue),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(a.label, style: ts(13, FontWeight.w800, C.ink)),
                              const SizedBox(height: 2),
                              Text(a.address, style: ts(11, FontWeight.w500, C.grey, h: 1.5)),
                            ]),
                          ),
                          if (a.isDefault)
                            Text('افتراضي', style: ts(10, FontWeight.w800, C.blue)),
                        ]),
                        const SizedBox(height: 10),
                        Row(children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => app.setDefaultAddress(a.id),
                              child: Container(
                                height: 38,
                                decoration: BoxDecoration(
                                  color: C.soft,
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Center(child: Text('خليه الافتراضي', style: ts(11, FontWeight.w800, C.blue))),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => app.deleteAddress(a.id),
                              child: Container(
                                height: 38,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFECEC),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Center(child: Text('حذف', style: ts(11, FontWeight.w800, C.red))),
                              ),
                            ),
                          ),
                        ]),
                      ]),
                    )),
                const SizedBox(height: 6),
                PrimaryBtn(busy ? 'لحظة...' : 'إضافة عنوان', icon: Icons.add_location_alt_outlined,
                    onTap: busy ? null : _add),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}
