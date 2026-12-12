import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// قفل الشاشة (Screen Wake Lock API) لصفحة المندوب في المتصفح.
/// الشاشة مابتقفلش والمندوب شايل الموبايل في إيده.
/// المتصفح بيفك القفل لوحده لما التاب يختفي، فبنطلبه تاني كل ما نوصل موقع جديد.
/// لو المتصفح مش بيدعمها، بنكمل عادي من غير قفل.
JSObject? _sentinel;
bool _wanted = false;

bool _isHeld() {
  final s = _sentinel;
  if (s == null) return false;
  try {
    final released = s['released'];
    return !((released as JSBoolean?)?.toDart ?? false);
  } catch (_) {
    return false;
  }
}

Future<void> _acquire() async {
  if (!_wanted || _isHeld()) return;
  try {
    final nav = globalContext['navigator'] as JSObject?;
    final lock = nav?['wakeLock'] as JSObject?;
    if (lock == null) return;
    final req = lock.callMethod<JSPromise<JSObject?>>('request'.toJS, 'screen'.toJS);
    _sentinel = await req.toDart;
  } catch (_) {
    // مفيش دعم أو الإذن مرفوض: بنكمل من غير قفل
  }
}

Future<void> wakeLockOn() async {
  _wanted = true;
  await _acquire();
}

Future<void> wakeLockOff() async {
  _wanted = false;
  final s = _sentinel;
  _sentinel = null;
  if (s == null) return;
  try {
    s.callMethod<JSAny?>('release'.toJS);
  } catch (_) {}
}
