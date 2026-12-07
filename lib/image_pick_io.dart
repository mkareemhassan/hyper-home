import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

/// صورة مختارة من الجهاز، جاهزة للرفع.
class PickedImage {
  final Uint8List bytes;
  final String name;
  const PickedImage(this.bytes, this.name);
}

/// فتح معرض الصور واختيار صورة (أندرويد/آيفون).
Future<PickedImage?> pickImageFile() async {
  final p = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    imageQuality: 80,
    maxWidth: 1200,
  );
  if (p == null) return null;
  return PickedImage(await p.readAsBytes(), p.name);
}
