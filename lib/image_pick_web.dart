import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

/// صورة مختارة من الجهاز، جاهزة للرفع.
class PickedImage {
  final Uint8List bytes;
  final String name;
  const PickedImage(this.bytes, this.name);
}

/// فتح مستعرض الملفات واختيار صورة — نسخة الويب.
/// بنستخدم input[type=file] مباشرة بدل image_picker عشان المتصفح
/// يوصّل الملف لدارت على طول.
Future<PickedImage?> pickImageFile() {
  final completer = Completer<PickedImage?>();
  final input = html.FileUploadInputElement()
    ..accept = 'image/*'
    ..setAttribute('style', 'display:none');
  html.document.body?.append(input);

  void finish(PickedImage? v) {
    if (!completer.isCompleted) completer.complete(v);
    input.remove();
  }

  // بعض المتصفحات بتبعت cancel قبل ما توصّل الملف، فبنستنى شوية
  // وبعدين نقفل — لو الملف وصل قبل كده، الاختيار بيكمل عادي.
  input.on['cancel'].listen((_) {
    Future.delayed(const Duration(milliseconds: 900), () => finish(null));
  });
  input.onChange.listen((_) async {
    final files = input.files;
    if (files == null || files.isEmpty) {
      finish(null);
      return;
    }
    final file = files.first;
    if (file.size > 12 * 1024 * 1024) {
      finish(null);
      return;
    }
    try {
      final reader = html.FileReader()..readAsArrayBuffer(file);
      await reader.onLoadEnd.first;
      final buf = reader.result;
      if (buf is ByteBuffer) {
        finish(PickedImage(buf.asUint8List(), file.name));
      } else {
        finish(null);
      }
    } catch (_) {
      finish(null);
    }
  });

  input.click();
  return completer.future;
}
