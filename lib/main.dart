import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'admin.dart';
import 'courier.dart';
import 'splash.dart';
import 'data.dart';
import 'screens.dart';
import 'desktop.dart';
import 'remote.dart';
import 'state.dart';
import 'update.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await app.initAuth();
  // السيرفر الحقيقي: لو وصل، المنتجات تيجي من الداتابيز؛ لو لأ، الديمو شغال
  unawaited(remote.init());
  // عدّاد الزيارات: مرة كل فتح، وبيظهر في لوحة التحكم.
  unawaited(remote.recordVisit());
  // صفحة المندوب على نفس الموقع: /#/courier
  final frag = Uri.base.fragment.toLowerCase();
  final q = Uri.base.queryParameters;
  // بوابة المندوب بقت على المتصفح بس - التطبيق مابيفتحش شاشة المندوب خلاص.
  final isCourier = kIsWeb && (frag.contains('courier') || q['app'] == 'courier');
  // لوحة التحكم على نفس الموقع: /#/admin
  final isAdmin = frag.contains('admin') || q['app'] == 'admin';
  runApp(isAdmin ? const AdminApp() : (isCourier ? const CourierApp() : const HyperHomeApp()));
}

class HyperHomeApp extends StatelessWidget {
  const HyperHomeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'هايبر هوم',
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
      home: const UpdateGate(child: SplashGate(child: ResponsiveShell())),
    );
  }
}

/// بيختار بين موقع الديسكتوب وشاشات الموبايل حسب عرض الشاشة.
/// الموبايل زي ما هو بالظبط، والديسكتوب بيبدأ من 1000px.
class ResponsiveShell extends StatelessWidget {
  const ResponsiveShell({super.key});
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) => c.maxWidth >= 1000 ? const DesktopSite() : const Shell(),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: app,
      builder: (context, _) => Scaffold(
        body: IndexedStack(
          index: tab,
          children: const [
            HomeScreen(),
            OrdersScreen(),
            CartScreen(),
            SupportScreen(),
            ProfileScreen(),
          ],
        ),
        bottomNavigationBar: SizedBox(
          height: 86,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              Container(
                height: 68,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 18, offset: const Offset(0, -4))],
                ),
                child: Row(children: [
                  Expanded(child: _tab(0, Icons.home_outlined, Icons.home, 'الرئيسية')),
                  Expanded(child: _tab(1, Icons.receipt_long_outlined, Icons.receipt_long, 'طلباتي')),
                  // خانة النص الأصفر اللي كانت تحت زرار السلة اتشالت:
                  // كانت بتطلع من تحت الدايره، والليبل كان مستخبي وراها.
                  const Expanded(child: SizedBox(height: 68)),
                  Expanded(child: _tab(3, Icons.headset_mic_outlined, Icons.headset_mic, 'الدعم')),
                  Expanded(child: _tab(4, Icons.more_horiz, Icons.more_horiz, 'المزيد')),
                ]),
              ),
              Positioned(
                top: 0,
                child: GestureDetector(
                  onTap: () => setState(() => tab = 2),
                  child: Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: C.blue,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 4),
                      boxShadow: [BoxShadow(color: C.blue.withOpacity(0.35), blurRadius: 14, offset: const Offset(0, 6))],
                    ),
                    child: Stack(alignment: Alignment.center, children: [
                      const Icon(Icons.shopping_cart, color: Colors.white, size: 26),
                      if (app.count > 0)
                        Positioned(
                          top: 4,
                          right: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(color: C.red, borderRadius: BorderRadius.circular(8)),
                            child: Text('${app.count}', style: ts(8, FontWeight.w800, Colors.white)),
                          ),
                        ),
                    ]),
                  ),
                ),
              ),
            ],
          ),
        ),
          ),
        ),
      ),
    );
  }

  Widget _tab(int i, IconData icon, IconData active, String label) {
    final on = tab == i;
    final color = on ? C.blue : C.grey;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => tab = i),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(on ? active : icon, size: 22, color: color),
          const SizedBox(height: 4),
          Text(label, style: ts(9, FontWeight.w700, color)),
          const SizedBox(height: 4),
          Container(
            width: 18,
            height: 3,
            decoration: BoxDecoration(
              color: on ? C.blue : Colors.transparent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }
}
