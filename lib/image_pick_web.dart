import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:typed_data';

import 'image_pick_types.dart';

/// أقصى حجم للملف الأصلي اللي نقبله من المتصفح. الصور الكبيرة بتتصغّر قبل
/// الرفع، فالسقف ده بس للملفات الشاذة — وبيتقال لصاحب المتجر بالعربي لو
/// اتعدّى، مش بيرجع صامت.
const int _maxOriginalBytes = 40 * 1024 * 1024;

/// الصورة بعد التصغير: أطول ضلع 1600px، جودة JPEG 85.
const int _maxEdge = 1600;
const double _jpegQuality = 0.85;

/// تحت الحجم ده بنرفع الملف زي ما هو من غير إعادة ترميز.
const int _keepOriginalUnder = 400 * 1024;

/// فتح مستعرض الملفات واختيار صورة — نسخة الويب.
/// التصغير «أحسن جهد»: لو المتصفح عجز يقرا الصورة أو يرسمها على canvas،
/// بنرفع الملف الأصلي زي ما هو (لو في حدود الحجم) بدل ما نرفض الصورة.
/// الاختيار ما بيرجعش فاضي من غير سبب أبدًا.
Future<PickOutcome> pickImageFile() async {
  final input = html.FileUploadInputElement()
    ..accept = 'image/*'
    ..setAttribute('style', 'display:none');
  html.document.body?.append(input);

  final done = Completer<PickOutcome>();
  Timer? cancelTimer;
  var reading = false;

  void finish(PickOutcome outcome) {
    cancelTimer?.cancel();
    if (!done.isCompleted) done.complete(outcome);
    input.remove();
  }

  // أندرويد كروم ساعات بيبعت cancel وهو لسه بيوصّل الملف، وقراءة صورة كبيرة
  // بتاخد وقت. فـ cancel مش معناه إلغاء على طول: بنستنى شوية، ولو الملف وصل
  // في الوقت ده بنكمل بيه. مؤقت الإلغاء عمره ما بيقفل قبل قراءة ملف بدأت.
  input.on['cancel'].listen((_) {
    cancelTimer?.cancel();
    cancelTimer = Timer(const Duration(milliseconds: 2500), () {
      if (!reading && !done.isCompleted) finish(const PickOutcome.cancelled());
    });
  });

  input.onChange.listen((_) async {
    if (reading || done.isCompleted) return;
    final files = input.files;
    if (files == null || files.isEmpty) {
      // مش بنقفل هنا: لو الملف لسه بيوصل، مؤقت الإلغاء هيتصرف.
      return;
    }
    reading = true;
    cancelTimer?.cancel();
    final file = files.first;
    if (file.size > _maxOriginalBytes) {
      finish(PickOutcome.failed(
          'الصورة كبيرة أوي (${_mb(file.size)} ميجا). اختار صورة أقل من ٤٠ ميجا.'));
      return;
    }
    try {
      final original = await _readBytes(file);
      if (original == null || original.isEmpty) {
        finish(const PickOutcome.failed(
            'مقدرتش أقرا الملف من المتصفح، جرب تختار الصورة تاني'));
        return;
      }
      var bytes = original;
      if (file.size > _keepOriginalUnder) {
        final shrunk = await _shrink(file);
        if (shrunk != null && shrunk.isNotEmpty) {
          bytes = shrunk;
        }
      }
      finish(PickOutcome.picked(PickedImage(bytes, _safeName(file.name, 'jpg'))));
    } catch (e) {
      finish(PickOutcome.failed('مقدرتش أجهز الصورة: $e'));
    }
  });

  input.click();
  return done.future;
}

String _mb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

/// تصغير الصورة على canvas. بترجع null لو أي خطوة فشلت — والمستدعي
/// بيرفع الأصل في الحالة دي.
Future<Uint8List?> _shrink(html.File file) async {
  final url = html.Url.createObjectUrlFromBlob(file);
  final el = html.ImageElement()
    ..setAttribute('style', 'position:fixed;left:-99999px;top:0;width:1px;height:1px');
  html.document.body?.append(el);
  try {
    final loaded = Completer<bool>();
    el.onLoad.listen((_) {
      if (!loaded.isCompleted) loaded.complete(true);
    });
    el.onError.listen((_) {
      if (!loaded.isCompleted) loaded.complete(false);
    });
    el.src = url;
    final ok = await loaded.future.timeout(const Duration(seconds: 20), onTimeout: () => false);
    if (!ok) return null;

    final w = el.naturalWidth;
    final h = el.naturalHeight;
    var cw = w;
    var ch = h;
    if (w > 0 && h > 0 && (w > _maxEdge || h > _maxEdge)) {
      final scale = _maxEdge / (w > h ? w : h);
      cw = (w * scale).round();
      ch = (h * scale).round();
    }
    if (cw <= 0 || ch <= 0) return null;

    final canvas = html.CanvasElement(width: cw, height: ch);
    final ctx = canvas.context2D..imageSmoothingEnabled = true;
    ctx.drawImageScaled(el, 0, 0, cw, ch);
    final blob = await canvas.toBlob('image/jpeg', _jpegQuality);
    return await _readBytes(blob);
  } catch (_) {
    return null;
  } finally {
    el.remove();
    html.Url.revokeObjectUrl(url);
  }
}

/// قراءة بايتات أي blob. بنقراها data URL الأول (أوثق عبر نسخ دارت الجديدة
/// من ArrayBuffer)، وبعدها نجرب arrayBuffer لو الأول فشل.
Future<Uint8List?> _readBytes(html.Blob blob) async {
  final viaUrl = await _readAsDataUrl(blob);
  if (viaUrl != null && viaUrl.isNotEmpty) return viaUrl;
  return _readAsArrayBuffer(blob);
}

Future<Uint8List?> _readAsDataUrl(html.Blob blob) async {
  try {
    final reader = html.FileReader()..readAsDataUrl(blob);
    await reader.onLoadEnd.first;
    final res = reader.result;
    if (res is String) {
      final i = res.indexOf(',');
      if (i >= 0) {
        try {
          return base64Decode(res.substring(i + 1));
        } catch (_) {}
      }
    }
  } catch (_) {}
  return null;
}

Future<Uint8List?> _readAsArrayBuffer(html.Blob blob) async {
  try {
    final reader = html.FileReader()..readAsArrayBuffer(blob);
    await reader.onLoadEnd.first;
    final buf = reader.result;
    if (buf is ByteBuffer) return buf.asUint8List();
    if (buf is Uint8List) return buf;
    if (buf is List) return Uint8List.fromList(buf.cast<int>());
  } catch (_) {}
  return null;
}

String _safeName(String name, String ext) {
  final clean = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  if (clean.isEmpty) return 'image.$ext';
  if (!clean.contains('.')) return '$clean.$ext';
  return clean;
}
