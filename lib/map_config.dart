/// إعدادات الخريطة في مكان واحد.
/// المصدر الحالي: OpenStreetMap (مجاني، بدون مفتاح ولا كارت).
/// لو اتغير المزود بعدين، بيتغير هنا بس: رابط البلاطات والنسبة المطلوبة.
class MapConfig {
  /// قالب بلاطات الخريطة — {z}/{x}/{y} بتتبدل تلقائياً.
  static const tileUrlTemplate = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  /// النسبة اللي لازم تظهر على الخريطة (شرط استخدام بيانات OpenStreetMap).
  static const attributionText = '© OpenStreetMap contributors';
  static const attributionUrl = 'https://www.openstreetmap.org/copyright';

  /// اسم التطبيق اللي بيتبعت مع طلبات البلاطات.
  static const userAgent = 'com.hyperhome.hyper_home';

  static const minZoom = 5.0;
  static const maxZoom = 19.0;
  static const initialZoom = 15.0;
}
