/// شاشة المندوب في المتصفح: بنسأل المتصفح يخلي الشاشة صاحية وهو في التوصيل.
/// على الموبايل (أندرويد) مفيش حاجة هنا - الصفحة بقت في المتصفح بس.
import 'wake_lock_stub.dart' if (dart.library.js_util) 'wake_lock_web.dart' as impl;

Future<void> wakeLockOn() => impl.wakeLockOn();

Future<void> wakeLockOff() => impl.wakeLockOff();
