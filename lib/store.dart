import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// طلب أسبوعي للأساسيات. محفوظ على الجهاز دلوقتي.
class WeeklyPlan {
  final bool active;
  final int weekday;
  final Set<String> items;

  const WeeklyPlan({this.active = false, this.weekday = 5, this.items = const {}});

  WeeklyPlan copyWith({bool? active, int? weekday, Set<String>? items}) =>
      WeeklyPlan(active: active ?? this.active, weekday: weekday ?? this.weekday, items: items ?? this.items);

  Map<String, dynamic> toJson() => {'active': active, 'weekday': weekday, 'items': items.toList()};

  factory WeeklyPlan.fromJson(Map<String, dynamic> j) => WeeklyPlan(
        active: (j['active'] ?? false) as bool,
        weekday: (j['weekday'] as num?)?.toInt() ?? 5,
        items: ((j['items'] as List?) ?? const []).map((e) => e.toString()).toSet(),
      );
}

/// العقد بتاع الطلبات الأسبوعية. للربط بسيرفر: كلاس جديد بيطبق WeeklyApi.
abstract class WeeklyApi {
  Future<WeeklyPlan> load();
  Future<void> save(WeeklyPlan plan);
}

class LocalWeeklyApi implements WeeklyApi {
  static const _k = 'hh_weekly_v1';

  @override
  Future<WeeklyPlan> load() async {
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString(_k);
    if (raw == null || raw.isEmpty) {
      return const WeeklyPlan(items: {'p01', 'p07', 'p09', 'p12', 'p18'});
    }
    return WeeklyPlan.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
  }

  @override
  Future<void> save(WeeklyPlan plan) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_k, jsonEncode(plan.toJson()));
  }
}

/// خطوة في تتبع الطلب.
class TrackStep {
  final String title;
  final String note;
  final bool done;
  final String time;
  const TrackStep(this.title, this.note, this.done, this.time);
}

class TrackingInfo {
  final int etaMinutes;
  final String status;
  final List<TrackStep> steps;
  final String driver;
  final String driverPhone;
  final String vehicle;
  final bool delivered;
  const TrackingInfo({
    required this.etaMinutes,
    required this.status,
    required this.steps,
    required this.driver,
    required this.driverPhone,
    required this.vehicle,
    required this.delivered,
  });
}

/// العقد بتاع التتبع. دلوقتي محاكاة محلية، ولما يبقى فيه سيرفر بيتغير الكلاس بس.
abstract class TrackingApi {
  Future<TrackingInfo> track(int orderNo, DateTime placedAt, bool delivered);
}

class LocalTrackingApi implements TrackingApi {
  @override
  Future<TrackingInfo> track(int orderNo, DateTime placedAt, bool delivered) async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    final mins = DateTime.now().difference(placedAt).inMinutes;
    var stage = delivered ? 4 : (mins < 2 ? 1 : (mins < 9 ? 2 : (mins < 16 ? 3 : 4)));
    if (!delivered && stage >= 4) stage = 3;
    final eta = delivered ? 0 : (34 - mins).clamp(3, 34);
    String t(int m) {
      final d = DateTime.now().subtract(Duration(minutes: mins - m));
      final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
      final mm = d.minute.toString().padLeft(2, '0');
      return '$h:$mm ${d.hour < 12 ? 'ص' : 'م'}';
    }

    final steps = <TrackStep>[
      TrackStep('تم استلام الطلب', 'طلبك وصلنا وبدأنا تجهيزه', stage >= 0, t(0)),
      TrackStep('جاري التحضير', 'بنجهز الأصناف من الفرع', stage >= 1, t(2)),
      TrackStep('مع المندوب', 'المندوب استلم الطلب', stage >= 2, t(8)),
      TrackStep('في الطريق إليك', 'المندوب في الطريق لعنوانك', stage >= 3, t(12)),
      TrackStep('تم التوصيل', 'وصل طلبك بالهنا والشفا', stage >= 4, delivered ? t(mins) : ''),
    ];
    return TrackingInfo(
      etaMinutes: eta,
      status: steps[stage].title,
      steps: steps,
      driver: 'محمد عبد الله',
      driverPhone: '0100 000 0000',
      vehicle: 'موتوسيكل - ٣٤٥٦',
      delivered: delivered,
    );
  }
}

/// حفظ حالة الطلبات عشان تغيير المندوب يبان في صفحة العميل كمان.
abstract class OrdersApi {
  Future<Map<int, String>> statuses();
  Future<void> setStatus(int no, String status);
}

class LocalOrdersApi implements OrdersApi {
  static const _k = 'hh_order_status_v1';

  Future<SharedPreferences> get _sp => SharedPreferences.getInstance();

  @override
  Future<Map<int, String>> statuses() async {
    final sp = await _sp;
    final raw = sp.getString(_k);
    if (raw == null || raw.isEmpty) return {};
    final m = jsonDecode(raw) as Map<String, dynamic>;
    return m.map((k, v) => MapEntry(int.parse(k), v.toString()));
  }

  @override
  Future<void> setStatus(int no, String status) async {
    final m = await statuses();
    m[no] = status;
    final sp = await _sp;
    await sp.setString(_k, jsonEncode(m.map((k, v) => MapEntry(k.toString(), v))));
  }
}

WeeklyApi weeklyApi = LocalWeeklyApi();
OrdersApi ordersApi = LocalOrdersApi();
TrackingApi trackingApi = LocalTrackingApi();
