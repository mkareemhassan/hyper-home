import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'admin.dart';
import 'courier.dart';
import 'remote.dart';
import 'state.dart';
import 'store_app.dart';

/// نقطة بداية التطبيق (أندرويد) والموقع القديم: بتختار بين المتجر،
/// لوحة التحكم (/admin) وبوابة المندوب (/courier).
/// نسخة الويب للمتجر بقت من main_store.dart ولوحة التحكم من main_admin.dart.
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
