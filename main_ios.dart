import 'dart:async';

import 'package:flutter/material.dart';

import 'remote.dart';
import 'state.dart';
import 'store_app.dart';

/// نقطة بداية نسخة الآيفون.
///
/// زي الأندرويد في الشكل اللي العميل بيشوفه، بس من غير أي حاجة تخص المندوب أو
/// لوحة التحكم: التطبيق ده متجر بس. عشان كده مش بيستورد courier.dart ولا
/// admin.dart، فبلجن الموقع (geolocator) وبلجن الصور (image_picker) بيتشالوا
/// من بناء الآيفون خالص، والتطبيق مابيطلبش أي صلاحية.
///
/// كمان مابنمررش APP_VERSION_CODE هنا، ففحص التحديث اللي بيقارن بـ
/// app-version.json (رقم نسخة الأندرويد) بيفضل مقفول: مفيش رسالة "حمّل
/// التحديث" بتوّدي مستخدم الآيفون على ملف APK.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await app.initAuth();
  unawaited(remote.init());
  unawaited(remote.recordVisit());
  runApp(const HyperHomeApp());
}
