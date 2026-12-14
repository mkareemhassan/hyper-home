import 'package:image_picker/image_picker.dart';

import 'image_pick_types.dart';

/// فتح معرض الصور واختيار صورة (أندرويد/آيفون).
/// image_picker بيصغّر الصورة بنفسه (أطول ضلع 1600px، جودة 85) قبل ما ترجع لنا،
/// فالرفع بيبقى سريع حتى لو صورة الكاميرا كبيرة.
Future<PickOutcome> pickImageFile() async {
  try {
    final p = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (p == null) return const PickOutcome.cancelled();
    final bytes = await p.readAsBytes();
    if (bytes.isEmpty) {
      return const PickOutcome.failed('الملف اللي اخترته فاضي، جرب صورة تانية');
    }
    return PickOutcome.picked(PickedImage(bytes, p.name));
  } catch (e) {
    return PickOutcome.failed('مقدرتش أقرا الصورة من الجهاز: $e');
  }
}
