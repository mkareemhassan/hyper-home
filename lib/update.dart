import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'data.dart';

/// رقم إصدار التطبيق اللي اتبنى بيه. بييجي من pubspec وقت البناء
/// (الـ workflow بيقرا version: 1.11.0+111 ويحط 111 هنا).
const int kAppVersionCode = int.fromEnvironment('APP_VERSION_CODE', defaultValue: 0);
const String kAppVersionName = String.fromEnvironment('APP_VERSION_NAME', defaultValue: '1.11');

/// نسخة جوجل بلاي: ممنوع التطبيق ينزّل ويثبّت APK بنفسه (ده مخالف لسياسة بلاي).
/// الـ workflow بيبني الـ AAB بـ --dart-define=PLAY_BUILD=true، فزرار التحديث
/// بيفتح صفحة التطبيق على بلاي بدل ما ينزّل APK. نسخة الـ APK المباشر سايباها زي ما هي.
const bool kPlayBuild = bool.fromEnvironment('PLAY_BUILD', defaultValue: false);

/// صفحة التطبيق على جوجل بلاي (نفس الـ package name اللي على الكونسول).
const String kPlayListingUrl =
    'https://play.google.com/store/apps/details?id=com.hyperhome.hyper_home';

/// مكان ملف الإصدار (app-version.json مش version.json بتاع Flutter نفسه). على الويب بنقراه من نفس الموقع اللي التطبيق شغال منه،
/// وعلى الأندرويد من موقع هايبر هوم.
String get updateFileUrl {
  const override = String.fromEnvironment('UPDATE_URL');
  if (override.isNotEmpty) return override;
  if (kIsWeb) return Uri.base.resolve('app-version.json').toString();
  return 'https://hyperhome-eg.com/app-version.json';
}

class AppRelease {
  final int latest;
  final String version;
  final String apkUrl;
  final String notes;
  const AppRelease(this.latest, this.version, this.apkUrl, this.notes);
}

/// بيقرا /version.json. أي مشكلة (مفيش نت، الملف مش موجود، صيغة غلط)
/// بترجع null والتطبيق بيكمل عادي من غير ما يقف.
Future<AppRelease?> fetchRelease() async {
  try {
    // بنكسر الكاش: الملف صغير وبيتغير كل إصدار، والكاش بيدي نسخة قديمة
    final base = Uri.parse(updateFileUrl);
    final u = base.replace(queryParameters: {
      ...base.queryParameters,
      't': '${DateTime.now().millisecondsSinceEpoch}',
    });
    final r = await http.get(u, headers: {'cache-control': 'no-cache'}).timeout(const Duration(seconds: 6));
    if (r.statusCode != 200) return null;
    final m = jsonDecode(utf8.decode(r.bodyBytes));
    if (m is! Map) return null;
    final latest = int.tryParse('${m['latest']}');
    final url = '${m['url'] ?? ''}'.trim();
    if (latest == null || latest <= 0 || url.isEmpty) return null;
    final version = '${m['version'] ?? ''}'.trim();
    return AppRelease(
      latest,
      version.isEmpty ? '$latest' : version,
      url,
      '${m['notes'] ?? ''}'.trim(),
    );
  } catch (_) {
    return null;
  }
}

/// بيتأكد لو فيه نسخة أحدث ويوري رسالة عربية. تحديث اختياري مش إجباري:
/// الزرار بيفتح لينك الـ APK في المتصفح، و"لاحقاً" بيقفل الرسالة.
Future<void> checkForUpdate(BuildContext context) async {
  if (kAppVersionCode <= 0) return; // بناء من غير رقم إصدار: مفيش مقارنة
  final rel = await fetchRelease();
  if (rel == null || rel.latest <= kAppVersionCode) return;
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.system_update_alt, size: 20, color: C.blue),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text('فيه نسخة جديدة من التطبيق', style: ts(15, FontWeight.w900, C.ink))),
          ]),
          const SizedBox(height: 12),
          Text('النسخة ${rel.version} نزلت.', style: ts(13, FontWeight.w700, C.ink)),
          if (rel.notes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(rel.notes, style: ts(12, FontWeight.w500, C.grey, h: 1.6)),
          ],
          const SizedBox(height: 10),
          Text(
              kPlayBuild
                  ? 'التحديث بيتنزل من جوجل بلاي، وحسابك وعناوينك وطلباتك بتفضل زي ما هي.'
                  : 'التحديث بيتثبت فوق النسخة القديمة، وحسابك وعناوينك وطلباتك بتفضل زي ما هي.',
              style: ts(11, FontWeight.w500, C.grey, h: 1.6)),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: () async {
              Navigator.pop(ctx);
              // نسخة بلاي بتفتح صفحة المتجر؛ نسخة الـ APK بتفتح لينك التحميل المباشر زي ما كانت.
              final target = kPlayBuild ? kPlayListingUrl : rel.apkUrl;
              try {
                await launchUrl(Uri.parse(target), mode: LaunchMode.externalApplication);
              } catch (_) {}
            },
            child: Container(
              height: 46,
              decoration: BoxDecoration(color: C.blue, borderRadius: BorderRadius.circular(13)),
              child: Center(
                  child: Text(kPlayBuild ? 'افتح جوجل بلاي' : 'تحميل التحديث',
                      style: ts(13, FontWeight.w800, Colors.white))),
            ),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('لاحقاً', style: ts(12, FontWeight.w700, C.grey)),
          ),
        ]),
      ),
    ),
  );
}

/// بيلف التطبيق ويشغّل الفحص بعد ما السبلاش يخلص، في الخلفية.
class UpdateGate extends StatefulWidget {
  final Widget child;
  const UpdateGate({super.key, required this.child});
  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 2800), () {
        if (mounted) checkForUpdate(context);
      });
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
