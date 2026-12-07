import 'package:flutter/material.dart';
import 'data.dart';

/// سبلاش: اللوجو بيتجمع من 3 طبقات (العربية، الكلمة، الشريط) في ~1.5 ثانية.
class SplashGate extends StatefulWidget {
  final Widget child;
  const SplashGate({super.key, required this.child});
  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> with SingleTickerProviderStateMixin {
  late final AnimationController c;
  bool done = false;

  @override
  void initState() {
    super.initState();
    final qp = int.tryParse(Uri.base.queryParameters['splash'] ?? '');
    c = AnimationController(vsync: this, duration: Duration(milliseconds: qp ?? 1500));
    c.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) setState(() => done = true);
    });
    c.forward();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  Animation<double> _seg(double a, double b) =>
      CurvedAnimation(parent: c, curve: Interval(a, b, curve: Curves.easeOutCubic));

  @override
  Widget build(BuildContext context) {
    if (done) return widget.child;
    final cart = _seg(0.0, 0.45);
    final word = _seg(0.30, 0.70);
    final bar = _seg(0.55, 0.90);
    return Scaffold(
      backgroundColor: const Color(0xFF0A2C6D),
      body: Center(
        child: SizedBox(
          width: 250,
          height: 180,
          child: AnimatedBuilder(
            animation: c,
            builder: (context, _) => Stack(alignment: Alignment.center, children: [
              _layer('assets/logo_cart.png', cart.value, const Offset(-0.22, -0.05)),
              _layer('assets/logo_word.png', word.value, const Offset(0.16, 0.0)),
              _layer('assets/logo_bar.png', bar.value, const Offset(0.0, 0.16)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _layer(String asset, double t, Offset from) {
    final v = t.clamp(0.0, 1.0);
    return Transform.translate(
      offset: Offset(from.dx * 250 * (1 - v), from.dy * 180 * (1 - v)),
      child: Opacity(
        opacity: v,
        child: Image.asset(asset, width: 250, height: 180, fit: BoxFit.contain),
      ),
    );
  }
}
