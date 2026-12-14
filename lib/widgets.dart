import 'package:flutter/material.dart';
import 'data.dart';
import 'state.dart';

void go(BuildContext c, Widget w) {
  Navigator.of(c).push(MaterialPageRoute(builder: (_) => w));
}

/// صورة منتج أو قسم. المصدر ممكن يكون ملف مضمّن في التطبيق أو رابط جاي من
/// الداشبورد — نفس الواجهة بتشتغل مع الاتنين، فمفيش صور مكتوبة جوه الشاشات.
class PImg extends StatelessWidget {
  final String src;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? radius;
  const PImg(this.src, {super.key, this.width, this.height, this.fit = BoxFit.cover, this.radius});

  bool get isUrl => src.startsWith('http://') || src.startsWith('https://');

  @override
  Widget build(BuildContext context) {
    if (src.trim().isEmpty) {
      final box = Container(
        width: width,
        height: height,
        color: C.soft,
        child: const Icon(Icons.image_outlined, color: C.grey, size: 20),
      );
      if (radius == null) return box;
      return ClipRRect(borderRadius: radius!, child: box);
    }
    final img = isUrl
        ? Image.network(
            src,
            width: width,
            height: height,
            fit: fit,
            errorBuilder: (context, error, stack) => Container(
              width: width,
              height: height,
              color: C.soft,
              child: const Icon(Icons.image_not_supported_outlined, color: C.grey, size: 20),
            ),
          )
        : Image.asset(src, width: width, height: height, fit: fit);
    if (radius == null) return img;
    return ClipRRect(borderRadius: radius!, child: img);
  }
}

class SectionHead extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onTap;
  const SectionHead(this.title, {super.key, this.action, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
      child: Row(
        children: [
          Text(title, style: ts(17, FontWeight.w800, C.ink)),
          const Spacer(),
          if (action != null)
            GestureDetector(
              onTap: onTap,
              child: Row(children: [
                Text(action!, style: ts(12, FontWeight.w700, C.blue)),
                const SizedBox(width: 2),
                const Icon(Icons.chevron_left, size: 16, color: C.blue),
              ]),
            ),
        ],
      ),
    );
  }
}

class OffBadge extends StatelessWidget {
  final int off;
  const OffBadge(this.off, {super.key});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(color: C.red, borderRadius: BorderRadius.circular(8)),
      child: Text('-$off%', style: ts(11, FontWeight.w800, Colors.white)),
    );
  }
}

class AddBtn extends StatelessWidget {
  final Product p;
  const AddBtn(this.p, {super.key});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => app.add(p),
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(color: C.blue, borderRadius: BorderRadius.circular(10)),
        child: const Icon(Icons.add, size: 18, color: Colors.white),
      ),
    );
  }
}

class QtyStepper extends StatelessWidget {
  final int qty;
  final VoidCallback onAdd;
  final VoidCallback onSub;
  final double size;
  const QtyStepper({super.key, required this.qty, required this.onAdd, required this.onSub, this.size = 30});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(10)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        InkWell(
          onTap: onAdd,
          child: SizedBox(width: size, height: size, child: const Icon(Icons.add, size: 16, color: C.blue)),
        ),
        SizedBox(width: 22, child: Text('$qty', textAlign: TextAlign.center, style: ts(13, FontWeight.w800, C.ink))),
        InkWell(
          onTap: onSub,
          child: SizedBox(width: size, height: size, child: const Icon(Icons.remove, size: 16, color: C.blue)),
        ),
      ]),
    );
  }
}

class PriceLine extends StatelessWidget {
  final Product p;
  final double size;
  const PriceLine(this.p, {super.key, this.size = 14});
  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Text(money(p.price), style: ts(size, FontWeight.w800, C.blue)),
      if (p.hasOffer) ...[
        const SizedBox(width: 5),
        Text(money(p.oldPrice!),
            style: ts(size - 3, FontWeight.w500, C.grey).copyWith(decoration: TextDecoration.lineThrough)),
      ],
    ]);
  }
}

class Stars extends StatelessWidget {
  final double rating;
  const Stars(this.rating, {super.key});
  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: List.generate(5, (i) {
      final full = rating >= i + 0.75;
      final half = !full && rating >= i + 0.25;
      return Icon(full ? Icons.star : (half ? Icons.star_half : Icons.star_border),
          size: 16, color: C.yellow);
    }));
  }
}

class Field extends StatelessWidget {
  final String hint;
  final String? initial;
  final TextEditingController? controller;
  final TextInputType? type;
  final bool obscure;
  const Field({super.key, required this.hint, this.initial, this.controller, this.type, this.obscure = false});

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: type,
      obscureText: obscure,
      style: ts(14, FontWeight.w600, C.ink),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: ts(13, FontWeight.w500, C.grey),
        filled: true,
        fillColor: C.bg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: C.line)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: C.line)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.blue)),
      ),
    );
  }
}

class PrimaryBtn extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  const PrimaryBtn(this.label, {super.key, this.onTap, this.icon});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [C.blue, C.blue2]),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [BoxShadow(color: C.blue.withOpacity(0.28), blurRadius: 16, offset: const Offset(0, 6))],
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[Icon(icon, color: Colors.white, size: 20), const SizedBox(width: 8)],
          Text(label, style: ts(15, FontWeight.w800, Colors.white)),
        ]),
      ),
    );
  }
}

class TopBar extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const TopBar(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 14),
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [C.navy, C.blue], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
      ),
      child: SafeArea(
        bottom: false,
        child: Row(children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_forward, color: Colors.white),
          ),
          Expanded(child: Text(title, textAlign: TextAlign.center, style: ts(16, FontWeight.w800, Colors.white))),
          SizedBox(width: 48, child: trailing ?? const SizedBox()),
        ]),
      ),
    );
  }
}
