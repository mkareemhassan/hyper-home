/// اختيار صورة من جهاز المستخدم — نسخة الويب بتستخدم input file مباشر
/// وبتصغّر الصورة قبل الرفع، ونسخة الموبايل بتستخدم image_picker.
export 'image_pick_types.dart';
export 'image_pick_io.dart' if (dart.library.html) 'image_pick_web.dart';
