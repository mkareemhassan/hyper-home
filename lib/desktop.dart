import 'package:flutter/material.dart';
import 'data.dart';
import 'screens.dart';
import 'state.dart';
import 'widgets.dart';

/// موقع الديسكتوب: لayout من تصميم كريم، بيظهر بس على الشاشات العريضة (>= 1000px).
/// الموبايل بيفضل على شاشات الأبليكيشن زي ما هي — مفيش أي تغيير فيها.
const _topNavy = Color(0xFF0B2E72);
const _navTop = Color(0xFF16348F);
const _navBottom = Color(0xFF2357C8);
const _maxW = 1240.0;

class DesktopSite extends StatefulWidget {
  const DesktopSite({super.key});
  @override
  State<DesktopSite> createState() => _DesktopSiteState();
}

class _DesktopSiteState extends State<DesktopSite> {
  final searchC = TextEditingController();
  final scroll = ScrollController();
  String q = '';

  final catsKey = GlobalKey();
  final offersKey = GlobalKey();

  @override
  void dispose() {
    searchC.dispose();
    scroll.dispose();
    super.dispose();
  }

  void _to(GlobalKey k) {
    final ctx = k.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      body: AnimatedBuilder(
        animation: app,
        builder: (context, _) => SingleChildScrollView(
          controller: scroll,
          child: Column(children: [
            _topBar(context),
            _header(context),
            _nav(context),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxW),
                child: Column(children: [
                  const SizedBox(height: 16),
                  _hero(context),
                  const SizedBox(height: 16),
                  _catsStrip(context),
                  const SizedBox(height: 16),
                  _offers(context),
                  const SizedBox(height: 20),
                  _trustStrip(context),
                  const SizedBox(height: 18),
                  _footer(context),
                  const SizedBox(height: 24),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  // ------------------------------- الشريط العلوي -------------------------------
  Widget _topBar(BuildContext context) {
    return Container(
      color: _topNavy,
      height: 34,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxW),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              const Icon(Icons.person_outline, size: 15, color: Colors.white70),
              const SizedBox(width: 6),
              Text('مرحبا في هايبر هوم', style: ts(11.5, FontWeight.w600, Colors.white70)),
              const Spacer(),
              const Icon(Icons.local_shipping_outlined, size: 15, color: Colors.white70),
              const SizedBox(width: 6),
              Text('متوفر التوصيل لجميع المناطق', style: ts(11.5, FontWeight.w600, Colors.white70)),
              const SizedBox(width: 14),
              Container(width: 1, height: 14, color: Colors.white24),
              const SizedBox(width: 14),
              const Icon(Icons.headset_mic_outlined, size: 15, color: Colors.white70),
              const SizedBox(width: 6),
              Text('الدعم الفني', style: ts(11.5, FontWeight.w600, Colors.white70)),
            ]),
          ),
        ),
      ),
    );
  }

  // --------------------------------- الهيدر ---------------------------------
  Widget _header(BuildContext context) {
    return Container(
      color: Colors.white,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxW),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Row(children: [
              Container(
                width: 104,
                height: 104,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: _topNavy,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Image.asset(Img.logo, fit: BoxFit.contain),
              ),
              const SizedBox(width: 28),
              Expanded(
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6F8FE),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: C.line),
                  ),
                  child: Row(children: [
                    const Icon(Icons.search, size: 20, color: C.grey),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: searchC,
                        textAlignVertical: TextAlignVertical.center,
                        style: ts(12.5, FontWeight.w600, C.ink),
                        decoration: InputDecoration(
                          isCollapsed: true,
                          border: InputBorder.none,
                          hintText: 'ابحث عن منتج ...',
                          hintStyle: ts(12.5, FontWeight.w500, C.grey),
                        ),
                        onChanged: (v) => setState(() => q = v.trim()),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(width: 24),
              Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.favorite_border, size: 22, color: _topNavy),
                const SizedBox(height: 2),
                Text('المفضلة', style: ts(10.5, FontWeight.w700, _topNavy)),
              ]),
              const SizedBox(width: 24),
              GestureDetector(
                onTap: () => go(context, const CartScreen()),
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(color: _navTop, borderRadius: BorderRadius.circular(10)),
                  child: Row(children: [
                    Stack(clipBehavior: Clip.none, children: [
                      const Icon(Icons.shopping_cart, size: 20, color: Colors.white),
                      if (app.count > 0)
                        Positioned(
                          top: -8,
                          right: -8,
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 19),
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: C.red,
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(color: Colors.white, width: 1.6),
                            ),
                            child: Center(child: Text('${app.count}', style: ts(10.5, FontWeight.w900, Colors.white))),
                          ),
                        ),
                    ]),
                    const SizedBox(width: 10),
                    Text('سلة المشتريات', style: ts(12, FontWeight.w800, Colors.white)),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  // --------------------------------- الناف بار ---------------------------------
  Widget _nav(BuildContext context) {
    final items = <(String, IconData, VoidCallback)>[
      ('الرئيسية', Icons.home, () => scroll.animateTo(0, duration: const Duration(milliseconds: 400), curve: Curves.easeOut)),
      ('الأقسام', Icons.grid_view, () => _to(catsKey)),
      ('العروض والخصومات', Icons.percent, () => _to(offersKey)),
      ('طلباتي', Icons.receipt_long, () => go(context, const OrdersScreen())),
      ('حسابي', Icons.person_outline, () => go(context, const ProfileScreen())),
      ('عن المتجر', Icons.info_outline, () => _info(context)),
      ('تواصل معنا', Icons.phone_in_talk_outlined, () => _info(context)),
    ];
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [_navTop, _navBottom], begin: Alignment.centerRight, end: Alignment.centerLeft),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxW),
          child: SizedBox(
            height: 48,
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              for (int i = 0; i < items.length; i++)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: items[i].$3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                      decoration: BoxDecoration(
                        color: i == 0 ? C.yellow : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(children: [
                        Icon(items[i].$2, size: 17, color: i == 0 ? _topNavy : Colors.white),
                        const SizedBox(width: 7),
                        Text(items[i].$1,
                            style: ts(12.5, FontWeight.w800, i == 0 ? _topNavy : Colors.white)),
                        if (i == 0) ...[
                          const SizedBox(width: 3),
                          const Icon(Icons.keyboard_arrow_down, size: 16, color: _topNavy),
                        ],
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }

  void _info(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('هايبر هوم', style: ts(15, FontWeight.w900, C.ink)),
        content: Text(
          'هايبر هوم - سوبر ماركت أونلاين في بني سويف.\nتوصيل لكل المناطق، ودفع آمن، وإرجاع واستبدال.\nالدعم الفني شغال على مدار الساعة.',
          style: ts(12.5, FontWeight.w600, C.grey, h: 1.8),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('تمام', style: ts(12, FontWeight.w800, C.blue))),
        ],
      ),
    );
  }

  // ---------------------------------- الهيرو ----------------------------------
  Widget _hero(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 1600 / 600,
        child: Stack(children: [
          Positioned.fill(
            child: Image.asset('assets/banner_final_v2.jpg', fit: BoxFit.cover, alignment: Alignment.center),
          ),
          Positioned(
            left: 14,
            top: 0,
            bottom: 0,
            child: Center(child: _arrow(Icons.chevron_left)),
          ),
          Positioned(
            right: 14,
            top: 0,
            bottom: 0,
            child: Center(child: _arrow(Icons.chevron_right)),
          ),
          Positioned(
            bottom: 12,
            left: 0,
            right: 0,
            child: Align(
              alignment: const Alignment(-0.12, 0),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (int i = 0; i < 4; i++)
                  Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 3.5),
                    decoration: BoxDecoration(color: i == 0 ? C.yellow : Colors.white, shape: BoxShape.circle),
                  ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _arrow(IconData icon) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.85),
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.12), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Icon(icon, size: 22, color: _topNavy),
    );
  }

  // ------------------------------ شريط الأقسام ------------------------------
  Widget _catsStrip(BuildContext context) {
    return Container(
      key: catsKey,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
      child: Row(children: [
        for (final c in cats.take(8))
          _catTile(
            label: c.name,
            img: c.img,
            onTap: () => go(context, CategoryScreen(c.name)),
          ),
        // زي الموكاب: خضار وفاكهة أول الشريط من اليمين، وجميع الأقسام آخره من الشمال
        _catTile(
          label: 'جميع الأقسام',
          icon: Icons.grid_view_rounded,
          onTap: () => _to(catsKey),
        ),
      ]),
    );
  }

  Widget _catTile({required String label, String? img, IconData? icon, VoidCallback? onTap}) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: img == null ? C.blue : const Color(0xFFF7F9FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: C.line),
            ),
            child: img == null
                ? Icon(icon ?? Icons.grid_view_rounded, size: 26, color: Colors.white)
                : ClipRRect(borderRadius: BorderRadius.circular(11), child: PImg(img, width: 62, height: 62)),
          ),
          const SizedBox(height: 8),
          Text(label, textAlign: TextAlign.center, style: ts(10.5, FontWeight.w700, C.ink)),
        ]),
      ),
    );
  }

  // --------------------------------- العروض ---------------------------------
  Widget _offers(BuildContext context) {
    final list = q.isEmpty ? offers.take(5).toList() : searchProducts(q).take(5).toList();
    return Column(key: offersKey, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: C.red, borderRadius: BorderRadius.circular(9)),
          child: Row(children: [
            const Icon(Icons.local_fire_department, size: 15, color: Colors.white),
            const SizedBox(width: 5),
            Text(q.isEmpty ? 'عروض اليوم' : 'نتيجة البحث', style: ts(12.5, FontWeight.w900, Colors.white)),
          ]),
        ),
        const Spacer(),
        Text('عرض الكل', style: ts(11.5, FontWeight.w700, _topNavy)),
        const Icon(Icons.chevron_left, size: 18, color: _topNavy),
      ]),
      const SizedBox(height: 10),
      if (q.isNotEmpty && list.isEmpty)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 26),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.search_off, size: 26, color: C.grey),
            const SizedBox(width: 10),
            Text('مفيش منتج بالاسم ده', style: ts(13, FontWeight.w700, C.ink)),
          ]),
        )
      else
      SizedBox(
        height: 262,
        child: Row(children: [
          Expanded(flex: 2, child: _promoBlock(context)),
          for (final p in list) ...[
            const SizedBox(width: 10),
            Expanded(child: _productCard(context, p)),
          ],
        ]),
      ),
    ]);
  }

  Widget _productCard(BuildContext context, Product p) {
    final qty = app.qtyOf(p.id);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: PImg(p.img, width: double.infinity, height: 118),
          ),
          if (p.off > 0)
            Positioned(
              top: 6,
              right: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: C.red, borderRadius: BorderRadius.circular(6)),
                child: Text('-${p.off}%', style: ts(9.5, FontWeight.w900, Colors.white)),
              ),
            ),
          if (!p.stock)
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(color: Colors.white70, borderRadius: BorderRadius.circular(10)),
                child: Center(child: Text('غير متوفر', style: ts(11, FontWeight.w800, C.grey))),
              ),
            ),
        ]),
        const SizedBox(height: 8),
        Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, FontWeight.w800, C.ink)),
        Text(p.unit, style: ts(10, FontWeight.w600, C.grey)),
        const Spacer(),
        Row(children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(money(p.price), style: ts(12.5, FontWeight.w900, _topNavy)),
            if (p.oldPrice != null)
              Text(money(p.oldPrice!),
                  style: ts(10, FontWeight.w600, C.grey, h: 1).copyWith(decoration: TextDecoration.lineThrough)),
          ]),
          const Spacer(),
          GestureDetector(
            onTap: p.stock ? () => app.add(p) : null,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: p.stock ? _navTop : C.line,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Center(
                child: qty > 0 && p.stock
                    ? Text('$qty', style: ts(11.5, FontWeight.w900, Colors.white))
                    : const Icon(Icons.add, size: 18, color: Colors.white),
              ),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _promoBlock(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [_topNavy, _navBottom], begin: Alignment.topRight, end: Alignment.bottomLeft),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(
          top: -2,
          left: -2,
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: C.red,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: C.red.withOpacity(0.4), blurRadius: 14, offset: const Offset(0, 5))],
            ),
            child: const Icon(Icons.alarm_rounded, size: 31, color: Colors.white),
          ),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
        const SizedBox(height: 40),
        Transform.rotate(
          angle: -0.035,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(color: C.yellow, borderRadius: BorderRadius.circular(4)),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('خصومات', style: ts(21, FontWeight.w900, _topNavy, h: 1.05)),
              Text('هائلة', style: ts(27, FontWeight.w900, _topNavy, h: 1.05)),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        Text('لفترة محدودة', style: ts(12, FontWeight.w700, Colors.white70)),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(color: C.yellow, borderRadius: BorderRadius.circular(9)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text('تسوق الآن', style: ts(11.5, FontWeight.w900, _topNavy)),
            const Icon(Icons.chevron_left, size: 16, color: _topNavy),
          ]),
        ),
        ]),
      ]),
    );
  }

  // ------------------------------ شريط الثقة ------------------------------
  Widget _trustStrip(BuildContext context) {
    final items = <(String, String, IconData)>[
      ('دفع آمن', 'بطرق دفع متعددة', Icons.verified_user_outlined),
      ('توصيل سريع', 'لجميع المناطق', Icons.local_shipping_outlined),
      ('دعم فني متميز', 'خدمة على مدار الساعة', Icons.headset_mic_outlined),
      ('إرجاع واستبدال', 'بكل سهولة', Icons.sync_alt),
    ];
    return Row(children: [
      Expanded(
        flex: 2,
        child: Container(
          height: 74,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            color: C.yellow,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [BoxShadow(color: C.yellow.withOpacity(0.35), blurRadius: 12, offset: const Offset(0, 4))],
          ),
          child: Row(children: [
            const Icon(Icons.home_rounded, size: 28, color: _topNavy),
            const SizedBox(width: 10),
            Expanded(child: Text('هايبر هوم .. دائمًا أقرب ليك', style: ts(13, FontWeight.w900, _topNavy))),
          ]),
        ),
      ),
      const SizedBox(width: 10),
      for (final it in items) ...[
        Expanded(
          child: Container(
            height: 74,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.line)),
            child: Row(children: [
              Icon(it.$3, size: 24, color: _navBottom),
              const SizedBox(width: 9),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(it.$1, style: ts(11.5, FontWeight.w800, C.ink)),
                  Text(it.$2, style: ts(9.5, FontWeight.w600, C.grey)),
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(width: 10),
      ],
    ]);
  }

  Widget _footer(BuildContext context) {
    return Row(children: [
      Text('© هايبر هوم - بني سويف', style: ts(10.5, FontWeight.w600, C.grey)),
      const Spacer(),
      GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminEntry())),
        child: Text('لوحة التحكم', style: ts(10, FontWeight.w600, C.grey.withOpacity(0.8))),
      ),
    ]);
  }
}

/// مدخل لوحة التحكم من الموقع — صفحة مستقلة على /#/admin.
class AdminEntry extends StatelessWidget {
  const AdminEntry({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(backgroundColor: _topNavy, title: Text('لوحة التحكم', style: ts(14, FontWeight.w800, Colors.white))),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('لوحة التحكم على رابط مستقل', style: ts(15, FontWeight.w800, C.ink)),
            const SizedBox(height: 8),
            Text('/#/admin', style: ts(13, FontWeight.w700, C.blue)),
            const SizedBox(height: 16),
            Text('افتح الرابط في تاب جديد للدخول على لوحة التحكم.',
                textAlign: TextAlign.center, style: ts(12, FontWeight.w600, C.grey)),
          ]),
        ),
      ),
    );
  }
}
