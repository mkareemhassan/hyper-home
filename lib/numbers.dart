/// قراءة الأرقام اللي بيكتبها المستخدم مهما كانت لوحة المفاتيح.
///
/// المشكلة اللي الحاجة دي بتصلحها: لوحة المفاتيح العربية بتكتب ٢٥ بدل 25،
/// و int.tryParse بيرجع null عليها، فالفورم كان بيرفض من غير ما يقول أي حاجة.

const _arabicIndic = '٠١٢٣٤٥٦٧٨٩';
const _persian = '۰۱۲۳۴۵۶۷۸۹';

/// بيحوّل الأرقام العربية (٠-٩) والفارسية (۰-۹) لأرقام إنجليزية،
/// وبيحوّل الفاصلة العشرية العربية (٫) لنقطة، وبيشيل فاصل الآلاف العربي (٬).
String normalizeDigits(String input) {
  final out = StringBuffer();
  for (final rune in input.runes) {
    final ch = String.fromCharCode(rune);
    final ar = _arabicIndic.indexOf(ch);
    if (ar >= 0) {
      out.write(ar);
      continue;
    }
    final fa = _persian.indexOf(ch);
    if (fa >= 0) {
      out.write(fa);
      continue;
    }
    if (ch == '٫') {
      out.write('.');
      continue;
    }
    if (ch == '٬') {
      continue;
    }
    out.write(ch);
  }
  return out.toString();
}

/// رقم صحيح من خانة كتبها المستخدم: بيفهم ٢٥ و ۲۵ و 25 و 1,000 و 25.0 و "25 ج.م".
/// بيرجع null لو مفيش رقم مفهوم، عشان الشاشة تقول للمستخدم إيه الغلط.
int? parseIntLoose(String? raw) {
  final v = parseNumLoose(raw);
  if (v == null) return null;
  return v.round();
}

/// نفس الحكاية بس بيرجع الرقم بكسوره (مش مستخدم في الفورمات، متاح لو احتجناه).
num? parseNumLoose(String? raw) {
  if (raw == null) return null;
  var s = normalizeDigits(raw).trim();
  if (s.isEmpty) return null;
  // مسافات وأي حاجة زي "ج.م" أو "جنيه" أو "EGP" حوالين الرقم.
  s = s.replaceAll('ج.م', '').replaceAll('جنيه', '');
  s = s.replaceAll(RegExp(r'egp|le\b', caseSensitive: false), '');
  s = s.replaceAll(RegExp(r'[\s,\u00A0\u200E\u200F]'), '');
  if (s.isEmpty) return null;
  final v = double.tryParse(s);
  if (v == null || v.isNaN || v.isInfinite) return null;
  return v;
}

/// أرقام بس (للموبايل): بيحوّل الأرقام العربية ويشيل المسافات والشرطات.
String normalizePhone(String raw) {
  return normalizeDigits(raw).replaceAll(RegExp(r'[\s\-\u00A0\u200E\u200F]'), '');
}
