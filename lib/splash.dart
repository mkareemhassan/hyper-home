import 'package:flutter/material.dart';
import 'data.dart';

/// سبلاش: خلفية بيضاء، اللوجو بيكبر من 55% لـ 100% في 0.85 ثانية،
/// يثبت لحظة، وبعدها الصفحة الرئيسية بتظهر تحته في 0.45 ثانية.
/// ?splash=0 بيشيل السبلاش خالص (للتجربة)، ?splash=<ms> بيغير المدة الكلية.
class SplashGate extends StatefulWidget {
  final Widget child;
  const SplashGate({super.key, required this.child});
  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> with SingleTickerProviderStateMixin {
  static const int _baseMs = 1650; // 850 كبر + 350 ثبات + 450 ظهور الرئيسية

  late final AnimationController c;
  bool done = false;

  @override
  void initState() {
    super.initState();
    final qp = Uri.base.queryParameters['splash'];
    final ms = int.tryParse(qp ?? '');
    final skip = qp == '0';
    c = AnimationController(vsync: this, duration: Duration(milliseconds: ms == null || ms <= 0 ? _baseMs : ms));
    if (skip) {
      done = true;
    } else {
      c.addStatusListener((s) {
        if (s == AnimationStatus.completed && mounted) setState(() => done = true);
      });
      c.forward();
    }
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (done) return widget.child;
    // نسبة من المدة الكلية: الكبر لحد 0.515، الثبات لحد 0.727، وبعدها الرئيسية تظهر.
    final zoom = CurvedAnimation(parent: c, curve: const Interval(0.0, 0.515, curve: Curves.easeOutCubic));
    final reveal = CurvedAnimation(parent: c, curve: const Interval(0.727, 1.0, curve: Curves.easeInOut));
    return Stack(children: [
      widget.child,
      AnimatedBuilder(
        animation: c,
        builder: (context, _) {
          final scale = 0.55 + 0.45 * zoom.value + 0.2 * reveal.value;
          return Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                opacity: (1 - reveal.value).clamp(0.0, 1.0),
                child: Container(
                  color: Colors.white,
                  child: Center(
                    child: SizedBox(
                      width: 250,
                      height: 180,
                      child: Transform.scale(
                        scale: scale,
                        child: Image.asset(Img.logo, fit: BoxFit.contain),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ]);
  }
}
