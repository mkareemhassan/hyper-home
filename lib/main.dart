import 'package:flutter/material.dart';
import 'courier.dart';
import 'data.dart';
import 'screens.dart';
import 'state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await app.initAuth();
  // صفحة المندوب على نفس الموقع: /#/courier
  final frag = Uri.base.fragment.toLowerCase();
  final q = Uri.base.queryParameters;
  final isCourier = frag.contains('courier') || q['app'] == 'courier';
  runApp(isCourier ? const CourierApp() : const HyperHomeApp());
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
      home: const Shell(),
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
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.07), blurRadius: 16, offset: const Offset(0, -3))],
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 64,
              child: Row(children: [
                _item(0, Icons.home_outlined, Icons.home, 'الرئيسية'),
                _item(1, Icons.receipt_long_outlined, Icons.receipt_long, 'طلباتي'),
                _item(2, Icons.shopping_cart_outlined, Icons.shopping_cart, 'تسوق الآن', pill: true),
                _item(3, Icons.headset_mic_outlined, Icons.headset_mic, 'الدعم'),
                _item(4, Icons.person_outline, Icons.person, 'المزيد'),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(int i, IconData icon, IconData active, String label, {bool pill = false}) {
    final on = tab == i;
    final color = on ? C.blue : C.grey;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => tab = i),
        child: Container(
          height: 64,
          alignment: Alignment.center,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (pill)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(
                  color: on ? C.yellow : C.soft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Stack(clipBehavior: Clip.none, children: [
                  Icon(icon, size: 20, color: C.ink),
                  if (app.count > 0)
                    Positioned(
                      top: -8,
                      right: -10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(color: C.red, borderRadius: BorderRadius.circular(8)),
                        child: Text('${app.count}', style: ts(8, FontWeight.w800, Colors.white)),
                      ),
                    ),
                ]),
              )
            else
              Icon(on ? active : icon, size: 21, color: color),
            const SizedBox(height: 4),
            Text(label,
                style: ts(9, FontWeight.w800, pill && on ? C.ink : color)),
          ]),
        ),
      ),
    );
  }
}
