import 'dart:async';
import 'dart:js_util' as jsu;

/// قفل الشاشة (Screen Wake Lock API) لصفحة المندوب في المتصفح.
/// الشاشة مابتقفلش وهو في التوصيل، والمتصفح بيفك القفل لوحده لما التاب يختفي،
/// فبنطلبه تاني لما يرجع. لو المتصفح مش بيدعمها، بنكمل عادي من غير قفل.
Object? _sentinel;
bool _wired = false;
bool _wanted = false;

bool _pageVisible() {
  try {
    final doc = jsu.getProperty<Object>(jsu.globalThis, 'document');
    return jsu.getProperty<String>(doc, 'visibilityState') == 'visible';
  } catch (_) {
    return true;
  }
}

Future<void> _acquire() async {
  if (!_wanted || !_pageVisible()) return;
  try {
    final nav = jsu.getProperty<Object>(jsu.globalThis, 'navigator');
    final lock = jsu.getProperty<Object?>(nav, 'wakeLock');
    if (lock == null) return;
    final req = jsu.callMethod<Object?>(lock, 'request', ['screen']);
    _sentinel = await jsu.promiseToFuture<Object?>(req);
  } catch (_) {
    // مفيش دعم أو الإذن مرفوض: بنكمل من غير قفل
  }
}

void _wire() {
  if (_wired) return;
  _wired = true;
  try {
    final doc = jsu.getProperty<Object>(jsu.globalThis, 'document');
    jsu.callMethod<void>(doc, 'addEventListener', [
      'visibilitychange',
      jsu.allowInterop((_) {
        if (_pageVisible()) {
          _acquire();
        } else {
          _sentinel = null;
        }
      }),
    ]);
  } catch (_) {}
}

Future<void> wakeLockOn() async {
  _wanted = true;
  _wire();
  await _acquire();
}

Future<void> wakeLockOff() async {
  _wanted = false;
  final s = _sentinel;
  _sentinel = null;
  if (s == null) return;
  try {
    await jsu.promiseToFuture<Object?>(jsu.callMethod<Object?>(s, 'release'));
  } catch (_) {}
}
