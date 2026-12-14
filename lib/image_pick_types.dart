import 'dart:typed_data';

/// صورة مختارة من الجهاز، جاهزة للرفع.
class PickedImage {
  final Uint8List bytes;
  final String name;
  const PickedImage(this.bytes, this.name);
}

/// نتيجة اختيار صورة: صورة، أو إلغاء من المستخدم، أو فشل وسببه.
/// الاختيار عمره ما بيرجع صامت — لو فشل، السبب بيتقال لصاحب المتجر
/// في نافذة القسم/المنتج بدل ما الزر يبان كأنه ماعملش حاجة.
class PickOutcome {
  final PickedImage? image;

  /// سبب الفشل بالعربي، أو null لو الاختيار نجح أو المستخدم ألغى.
  final String? error;

  const PickOutcome._(this.image, this.error);
  const PickOutcome.picked(PickedImage img) : this._(img, null);
  const PickOutcome.cancelled() : this._(null, null);
  const PickOutcome.failed(String reason) : this._(null, reason);

  /// المستخدم قفل المستعرض من غير ما يختار حاجة — مش خطأ.
  bool get cancelled => image == null && error == null;
}
