import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'courier.dart';
import 'remote.dart';
import 'state.dart';
import 'store_app.dart';

/// نسخة المتجر على الويب (hyperhome-eg.com). مفيهاش أي كود من لوحة التحكم،
/// فالجافاسكريبت اللي بينزل للعميل أصغر.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await app.initAuth();
  unawaited(remote.init());
  unawaited(remote.recordVisit());
  final frag = Uri.base.fragment.toLowerCase();
  final q = Uri.base.queryParameters;
  final isCourier = kIsWeb && (frag.contains('courier') || q['app'] == 'courier');
  runApp(isCourier ? const CourierApp() : const HyperHomeApp());
}
