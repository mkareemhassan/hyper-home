import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'customer.dart';
import 'data.dart';
import 'state.dart';
import 'store.dart';

/// طبقة الاتصال بالسيرفر الحقيقي (Supabase).
/// لو الشبكة وقعت أو السيرفر رجع خطأ، التطبيق بيرجع للبيانات المضمّنة
/// (productsSeed / catsSeed) ويفضل شغال — الرابط مايبقاش فاضي أبداً.
const String supaUrl = 'https://mujqnofywwaixqsqviky.supabase.co';
const String supaKey = 'sb_publishable_Tf_lEmduv2xcwQByAA0d1Q_czc6qcsN';

const Duration _timeout = Duration(seconds: 8);

/// جلسة المشرف (Supabase Auth): توكن الدخول + توكن التجديد.
/// كل كتابة من لوحة التحكم بتبقى بتوكن الدخول، والقاعدة بترفض أي كتابة من غيره.
/// بنجدد الجلسة قبل ما تنتهي بتوكن التجديد، فصاحب المتجر مش محتاج يسجل دخول كل ساعة.
/// لو التجديد نفسه فشل، بنقول له "انتهت الجلسة" بدل ما الكتابة تفشل في صمت.
String? adminAccessToken;
String? adminRefreshToken;
DateTime? adminExpiresAt;

/// اتحط true لما التجديد يفشل، عشان الشاشة تطلب دخول تاني.
bool adminSessionExpired = false;

Future<void> _saveAdminSession(Map<String, dynamic> m) async {
  adminAccessToken = (m['access_token'] ?? '').toString();
  adminRefreshToken = (m['refresh_token'] ?? '').toString();
  final secs = (m['expires_in'] as num?)?.toInt() ?? 3600;
  adminExpiresAt = DateTime.now().add(Duration(seconds: secs));
  adminSessionExpired = false;
  try {
    final p = await SharedPreferences.getInstance();
    await p.setString('admin_access', adminAccessToken ?? '');
    await p.setString('admin_refresh', adminRefreshToken ?? '');
    await p.setString('admin_exp', adminExpiresAt!.toIso8601String());
  } catch (_) {}
}

Future<void> _clearAdminSession() async {
  adminAccessToken = null;
  adminRefreshToken = null;
  adminExpiresAt = null;
  adminSessionExpired = true;
  try {
    final p = await SharedPreferences.getInstance();
    await p.remove('admin_access');
    await p.remove('admin_refresh');
    await p.remove('admin_exp');
  } catch (_) {}
}

/// استرجاع الجلسة المحفوظة بعد إعادة تحميل الصفحة.
Future<void> restoreAdminSession() async {
  try {
    final p = await SharedPreferences.getInstance();
    adminAccessToken = p.getString('admin_access');
    adminRefreshToken = p.getString('admin_refresh');
    adminExpiresAt = DateTime.tryParse(p.getString('admin_exp') ?? '');
  } catch (_) {}
}

/// بتتأكد إن فيه جلسة صالحة، وبتجددها لو قربت تنتهي. بترجع false لو محتاج دخول.
Future<bool> ensureAdminSession() async {
  if (adminAccessToken == null && adminRefreshToken == null) await restoreAdminSession();
  if (adminAccessToken != null && adminExpiresAt != null &&
      DateTime.now().isBefore(adminExpiresAt!.subtract(const Duration(minutes: 2)))) {
    return true;
  }
  final rt = adminRefreshToken;
  if (rt == null || rt.isEmpty) {
    if (adminAccessToken == null) return false;
    await _clearAdminSession();
    return false;
  }
  try {
    final r = await http
        .post(Uri.parse('$supaUrl/auth/v1/token?grant_type=refresh_token'),
            headers: {'apikey': supaKey, 'Content-Type': 'application/json'},
            body: jsonEncode({'refresh_token': rt}))
        .timeout(_timeout);
    if (r.statusCode != 200) {
      await _clearAdminSession();
      return false;
    }
    await _saveAdminSession(jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>);
    return true;
  } catch (_) {
    return adminAccessToken != null;
  }
}

Map<String, String> get _headers => {
      'apikey': supaKey,
      'Authorization': 'Bearer ${adminAccessToken ?? supaKey}',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

enum CourierDeleteStatus { deleted, hasOpenOrders, failed }

class CourierDeleteResult {
  const CourierDeleteResult(this.status, {this.error});
  final CourierDeleteStatus status;
  final String? error;
}

class Remote {
  /// هل البيانات المعروضة حالياً جاية من السيرفر فعلاً؟
  bool live = false;

  /// السيرفر رد فعلًا بكتالوج فاضي (مفيش ولا منتج). ده مش نفس إن السيرفر
  /// واقع: في الحالة دي بنعرض «المتجر بيتجهّز» بدل منتجات الديمو.
  bool catalogEmpty = false;
  String? lastError;
  final Map<String, String> _uuidByCode = {};

  String? uuidOf(String code) => _uuidByCode[code];

  Future<bool> init() async {
    // الكتابة على السيرفر مش شرطها إن الكتالوج اتقرأ: وقت ما المتجر بيتجهّز
    // الكتالوج بيبقى فاضي، والداشبورد لسه لازم يحفظ على السيرفر. قبل كده
    // الحفظ كان بيروح للمخزن المحلي ويسكت، والحالة بترجع للي في الداتا.
    ordersApi = RemoteOrdersApi(this);
    trackingApi = RemoteTrackingApi(this);
    return await loadCatalog();
  }

  /// يقرأ الأقسام والمنتجات من قاعدة البيانات. بيرجع false لو فشل.
  Future<bool> loadCatalog() async {
    try {
      final cRes = await http
          .get(Uri.parse('$supaUrl/rest/v1/categories?select=id,name,image&order=sort_order.asc'),
              headers: _headers)
          .timeout(_timeout);
      if (cRes.statusCode != 200) throw 'categories ${cRes.statusCode}';
      final cList = jsonDecode(utf8.decode(cRes.bodyBytes)) as List;

      final pRes = await http
          .get(
              Uri.parse('$supaUrl/rest/v1/products?select=id,code,name,price,old_price,unit,description,image,stock,categories(name)&is_active=eq.true&order=code.asc'),
              headers: _headers)
          .timeout(_timeout);
      if (pRes.statusCode != 200) throw 'products ${pRes.statusCode}';
      final pList = jsonDecode(utf8.decode(pRes.bodyBytes)) as List;

      // مناطق التوصيل وأسعارها — بتقرأ من نفس الجدول اللي الداشبورد بتكتب فيه.
      final zRes = await http
          .get(
              Uri.parse('$supaUrl/rest/v1/delivery_zones?select=id,name,fee,sort_order&active=eq.true&order=sort_order.asc,name.asc'),
              headers: _headers)
          .timeout(_timeout);
      if (zRes.statusCode != 200) throw 'zones ${zRes.statusCode}';
      final zList = jsonDecode(utf8.decode(zRes.bodyBytes)) as List;
      final newZones = <Zone>[];
      for (final z in zList) {
        final m = z as Map<String, dynamic>;
        final name = (m['name'] ?? '').toString().trim();
        if (name.isEmpty) continue;
        newZones.add(Zone(
          (m['id'] ?? '').toString(),
          name,
          ((m['fee'] as num?) ?? 0).round(),
          sort: ((m['sort_order'] as num?) ?? 0).toInt(),
        ));
      }

      final newCats = <Cat>[];
      for (final c in cList) {
        final m = c as Map<String, dynamic>;
        final name = (m['name'] ?? '').toString();
        if (name.isEmpty) continue;
        newCats.add(Cat(
          name,
          (m['image'] ?? '').toString(),
          id: (m['id'] ?? '').toString(),
        ));
      }

      final newProducts = <Product>[];
      for (final p in pList) {
        final m = p as Map<String, dynamic>;
        final code = (m['code'] ?? '').toString();
        final name = (m['name'] ?? '').toString();
        if (code.isEmpty || name.isEmpty) continue;
        final catRel = m['categories'];
        final catName = catRel is Map ? (catRel['name'] ?? '').toString() : '';
        final price = (m['price'] as num?)?.toDouble() ?? 0;
        final old = (m['old_price'] as num?)?.toDouble();
        final stockQty = (m['stock'] as num?)?.toInt() ?? 0;
        _uuidByCode[code] = (m['id'] ?? '').toString();
        newProducts.add(Product(
          id: code,
          name: name,
          cat: catName,
          img: (m['image'] ?? '').toString(),
          unit: (m['unit'] ?? '').toString(),
          desc: (m['description'] ?? '').toString(),
          price: price.round(),
          oldPrice: old == null ? null : old.round(),
          stock: stockQty > 0,
        ));
      }

      if (newProducts.isEmpty) {
        // السيرفر رد ومفيش ولا منتج: دي مش حالة عطل، دي متجر فاضي.
        // مانوقعش على منتجات الديمو، عشان العميل مايطلبش حاجة مش موجودة.
        catalogEmpty = true;
        products = const [];
        cats = newCats;
        app.setZones(newZones);
        live = true;
        lastError = null;
        app.refresh();
        return true;
      }

      catalogEmpty = false;
      cats = newCats.isEmpty ? catsSeed : newCats;
      products = newProducts;
      app.setZones(newZones);
      live = true;
      lastError = null;
      app.refresh();
      return true;
    } catch (e) {
      live = false;
      lastError = e.toString();
      // fallback: البيانات المضمّنة، التطبيق بيفضل شغال
      products = productsSeed;
      cats = catsSeed;
      app.setZones(const []);
      app.refresh();
      return false;
    }
  }

  /// بيسجّل الطلب في قاعدة البيانات عن طريق دالة place_order.
  /// السيرفر هو اللي بيولّد رقم الطلب، وبيكتب الأصناف وسجل الحالة مع بعض.
  Future<String?> pushOrder(Order o,
      {String? customerName, String? phone, String? address, String? couponCode, int discount = 0, String? zone}) async {
    try {
      final items = <Map<String, dynamic>>[];
      for (final l in o.lines) {
        items.add({
          'product_id': _uuidByCode[l.p.id],
          'product_name': l.p.name,
          'unit_price': l.p.price,
          'quantity': l.qty,
        });
      }
      // مفتاح عشوائي للطلب: بيثبت إن اللي بيقرأ الطلب أو موقعه هو صاحبه.
      final claimKey = _newClaimKey();
      lastClaimKey = claimKey;
      // سعر التوصيل مش بيتبعت من التطبيق: السيرفر بيجيبه من جدول المناطق
      // بنفسه على اسم المنطقة دي، والإجمالي بيتحسب هناك برضه.
      final r = await rpc('place_order', {
        'p_claim_key': claimKey,
        'p_customer_name': customerName ?? '',
        'p_customer_phone': phone ?? '',
        'p_address': address ?? '',
        'p_payment_method': app.payment,
        'p_subtotal': o.lines.fold<int>(0, (a, l) => a + l.p.price * l.qty),
        'p_delivery_fee': 0,
        'p_discount': discount,
        'p_total': o.total,
        'p_items': items,
        'p_coupon_code': couponCode,
        'p_customer_token': customerApi.token,
        'p_zone': zone ?? '',
      });
      if (r is Map && r['ok'] == true) {
        return (r['order_number'] ?? '').toString();
      }
      lastError = 'place_order ${r is Map ? (r['error'] ?? r) : r}';
      return null;
    } catch (e) {
      lastError = e.toString();
      return null;
    }
  }

  /// خريطة رقم الطلب → حالته الحقيقية من قاعدة البيانات.
  Future<Map<int, String>> statuses() async {
    final out = <int, String>{};
    try {
      final res = await http
          .get(Uri.parse('$supaUrl/rest/v1/orders?select=order_number,status'),
              headers: _headers)
          .timeout(_timeout);
      if (res.statusCode != 200) return out;
      for (final r in jsonDecode(utf8.decode(res.bodyBytes)) as List) {
        final m = r as Map<String, dynamic>;
        final no = int.tryParse(RegExp(r'\d+').stringMatch((m['order_number'] ?? '').toString()) ?? '');
        if (no == null) continue;
        out[no] = arStatus((m['status'] ?? '').toString());
      }
    } catch (_) {}
    return out;
  }

  /// تغيير حالة طلب من لوحة التحكم. السجل بيتكتب مرة واحدة جوّه الدالة
  /// admin_set_order_status على السيرفر، فمفيش كتابة تانية من هنا: قبل كده
  /// كان كل تغيير بيتسجل مرتين بنفس الثانية.
  /// بترجع null لو السيرفر قبل التغيير، أو نص سبب الرفض. قبل كده كان
  /// النداء بيسكت عن أي رفض، فاللوحة كانت بتوري الشيب أخضر والحالة مش
  /// متحفظة أصلًا.
  Future<String?> setStatus(int no, String status) async {
    final en = enStatus(status);
    // حالة مش معروفة؟ مش بنكتب حاجة خالص بدل ما نكتب حالة غلط.
    if (en == null) return 'unknown_status';
    final r = await rpc('admin_set_order_status', {'p_order': 'HH-$no', 'p_status': en});
    if (r is Map && r['ok'] == true) return null;
    if (r is Map && r['error'] != null) return '${r['error']}';
    return lastError ?? 'no_response';
  }


  // ===================== لوحة التحكم =====================

  Future<Map<String, dynamic>?> adminLoad() async {
    try {
      final catRes = await http
          .get(Uri.parse('$supaUrl/rest/v1/categories?select=id,name,image&order=sort_order.asc'), headers: _headers)
          .timeout(_timeout);
      final proRes = await http
          .get(
              Uri.parse('$supaUrl/rest/v1/products?select=id,code,name,price,old_price,unit,description,image,stock,is_active,categories(name)&order=code.asc'),
              headers: _headers)
          .timeout(_timeout);
      final couRes = await http
          .get(Uri.parse('$supaUrl/rest/v1/couriers?select=id,name,phone,username,status&order=created_at.asc'), headers: _headers)
          .timeout(_timeout);
      // مناطق التوصيل: الداشبورد بيشوف الموقوفة كمان، مش الشغالة بس.
      final zonRes = await http
          .get(
              Uri.parse('$supaUrl/rest/v1/delivery_zones?select=id,name,fee,sort_order,active&order=sort_order.asc,name.asc'),
              headers: _headers)
          .timeout(_timeout);
      final ordRes = await http
          .get(
              Uri.parse('$supaUrl/rest/v1/orders?select=order_number,customer_name,customer_phone,address,created_at,total,status,delivery_zone,delivery_fee,couriers(name),order_items(quantity,product_name,unit_price)&order=created_at.desc&limit=100'),
              headers: _headers)
          .timeout(_timeout);
      if (catRes.statusCode != 200 || proRes.statusCode != 200 || ordRes.statusCode != 200) {
        lastError = 'admin ${catRes.statusCode}/${proRes.statusCode}/${ordRes.statusCode}';
        return null;
      }
      return {
        'categories': jsonDecode(utf8.decode(catRes.bodyBytes)),
        'products': jsonDecode(utf8.decode(proRes.bodyBytes)),
        'couriers': couRes.statusCode == 200 ? jsonDecode(utf8.decode(couRes.bodyBytes)) : [],
        'orders': jsonDecode(utf8.decode(ordRes.bodyBytes)),
        'zones': zonRes.statusCode == 200 ? jsonDecode(utf8.decode(zonRes.bodyBytes)) : [],
      };
    } catch (e) {
      lastError = e.toString();
      return null;
    }
  }

  /// يسجل زيارة واحدة. بتتنادى مرة كل فتح للتطبيق/الموقع.
  Future<void> recordVisit() async {
    try {
      await http
          .post(Uri.parse('$supaUrl/rest/v1/rpc/record_visit'), headers: _headers, body: jsonEncode({}))
          .timeout(_timeout);
    } catch (_) {}
  }

  /// إحصائيات الزيارات: النهاردة، الإجمالي، وآخر ٧ أيام.
  Future<Map<String, dynamic>?> visitStats() async {
    try {
      final r = await http
          .post(Uri.parse('$supaUrl/rest/v1/rpc/visit_stats'), headers: _headers, body: jsonEncode({}))
          .timeout(_timeout);
      if (r.statusCode != 200) {
        lastError = 'visits ${r.statusCode}';
        return null;
      }
      final d = jsonDecode(utf8.decode(r.bodyBytes));
      return d is Map<String, dynamic> ? d : null;
    } catch (e) {
      lastError = e.toString();
      return null;
    }
  }

  Future<bool> _write(String path, {String method = 'POST', Object? body, String prefer = 'return=minimal'}) async {
    try {
      // كل كتابة من لوحة التحكم لازم تكون بجلسة مشرف صالحة
      if (!await ensureAdminSession()) {
        lastError = 'session_expired';
        return false;
      }
      final uri = Uri.parse('$supaUrl/rest/v1/$path');
      final h = {..._headers, 'Prefer': prefer};
      http.Response res;
      if (method == 'POST') {
        res = await http.post(uri, headers: h, body: jsonEncode(body)).timeout(_timeout);
      } else if (method == 'PATCH') {
        res = await http.patch(uri, headers: h, body: jsonEncode(body)).timeout(_timeout);
      } else {
        res = await http.delete(uri, headers: h).timeout(_timeout);
      }
      if (res.statusCode >= 300) {
        lastError = '$path ${res.statusCode} ${utf8.decode(res.bodyBytes)}';
        return false;
      }
      return true;
    } catch (e) {
      lastError = e.toString();
      return false;
    }
  }

  /// نسخة من `_write` بترجّع الصفوف اللي السيرفر رجّعها فعلاً (return=representation).
  ///
  /// ليه؟ لأن `return=minimal` بيرجّع 204 حتى لو الـ PATCH أو الـ DELETE ماطابقش
  /// ولا صف — فالداشبورد كانت بتشيل الصنف من الشاشة وتسيب الصف في الجدول.
  /// null = الطلب فشل (السبب في lastError)، [] = الطلب نجح بس مفيش صف اتطابق.
  Future<List<dynamic>?> _writeRepr(String path, {String method = 'POST', Object? body}) async {
    try {
      if (!await ensureAdminSession()) {
        lastError = 'session_expired';
        return null;
      }
      final uri = Uri.parse('$supaUrl/rest/v1/$path');
      final h = {..._headers, 'Prefer': 'return=representation'};
      http.Response res;
      if (method == 'POST') {
        res = await http.post(uri, headers: h, body: jsonEncode(body)).timeout(_timeout);
      } else if (method == 'PATCH') {
        res = await http.patch(uri, headers: h, body: jsonEncode(body)).timeout(_timeout);
      } else {
        res = await http.delete(uri, headers: h).timeout(_timeout);
      }
      if (res.statusCode >= 300) {
        lastError = '$path ${res.statusCode} ${utf8.decode(res.bodyBytes)}';
        return null;
      }
      final d = jsonDecode(utf8.decode(res.bodyBytes));
      return d is List ? d : <dynamic>[];
    } catch (e) {
      lastError = e.toString();
      return null;
    }
  }

  /// إضافة أو تعديل منتج.
  ///
  /// التعديل بيستهدف `id` (الـ uuid بتاع الصف) لأن أي منتج بيتضاف من الداشبورد
  /// مالوش code، فكان `code=eq.` بيطابق صفر صفوف. لو الـ uuid مش متاح بنرجع للـ code.
  /// بيرجع false لو مفيش صف اتطابق — عشان الشاشة ماتقولش "تم" على حاجة ماحصلتش.
  Future<bool> saveProductRow({String? rowId, String? code, required Map<String, dynamic> row}) async {
    final hasId = rowId != null && rowId.isNotEmpty;
    final hasCode = code != null && code.isNotEmpty;
    if (!hasId && !hasCode) {
      final ins = await _writeRepr('products', body: row);
      return ins != null && ins.isNotEmpty;
    }
    final path = hasId
        ? 'products?id=eq.${Uri.encodeComponent(rowId)}'
        : 'products?code=eq.${Uri.encodeComponent(code!)}';
    final r = await _writeRepr(path, method: 'PATCH', body: row);
    if (r == null) return false;
    if (r.isEmpty) {
      lastError = 'no_row';
      return false;
    }
    return true;
  }

  /// مسح منتج. نفس القاعدة: `id` الأول، و false لو مفيش صف اتطابق.
  Future<bool> deleteProductRow({String? rowId, String? code}) async {
    final hasId = rowId != null && rowId.isNotEmpty;
    final hasCode = code != null && code.isNotEmpty;
    if (!hasId && !hasCode) {
      lastError = 'no_row';
      return false;
    }
    final path = hasId
        ? 'products?id=eq.${Uri.encodeComponent(rowId)}'
        : 'products?code=eq.${Uri.encodeComponent(code!)}';
    final r = await _writeRepr(path, method: 'DELETE');
    if (r == null) return false;
    if (r.isEmpty) {
      lastError = 'no_row';
      return false;
    }
    return true;
  }

  Future<String?> addCategoryRow(String name, String image) async {
    final rows = await _writeRepr('categories', body: {'name': name, 'image': image});
    if (rows == null) return null;
    if (rows.isEmpty || rows.first is! Map) {
      lastError = 'category_insert_returned_no_row';
      return null;
    }
    final id = ((rows.first as Map)['id'] ?? '').toString();
    if (id.isEmpty) {
      lastError = 'category_insert_missing_id';
      return null;
    }
    return id;
  }

  Future<bool> deleteCategoryRow(String name) =>
      _write('categories?name=eq.${Uri.encodeComponent(name)}', method: 'DELETE');

  /// مناطق التوصيل من الداشبورد: إضافة، تعديل السعر، حذف.
  Future<bool> saveZoneRow({String? id, required Map<String, dynamic> row}) async {
    if (id == null || id.isEmpty) return _write('delivery_zones', body: row);
    return _write('delivery_zones?id=eq.$id', method: 'PATCH', body: row);
  }

  Future<bool> deleteZoneRow(String id) => _write('delivery_zones?id=eq.$id', method: 'DELETE');

  /// دخول لوحة التحكم بحساب حقيقي على Supabase Auth.
  Future<bool> adminSignIn(String email, String password) async {
    try {
      final r = await http
          .post(Uri.parse('$supaUrl/auth/v1/token?grant_type=password'),
              headers: const {'apikey': supaKey, 'Content-Type': 'application/json'},
              body: jsonEncode({'email': email, 'password': password}))
          .timeout(_timeout);
      if (r.statusCode != 200) {
        await _clearAdminSession();
        return false;
      }
      await _saveAdminSession(jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>);
      return adminAccessToken != null && adminAccessToken!.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> saveCourierRow({String? id, required Map<String, dynamic> row}) async {
    if (id == null || id.isEmpty) return _write('couriers', body: row);
    return _write('couriers?id=eq.$id', method: 'PATCH', body: row);
  }

  /// يمسح المندوب بعد التأكد من السيرفر إن مفيش طلب مفتوح مسند له.
  /// مش بنعتمد على قايمة الطلبات المحمّلة في الداشبورد لأنها محدودة بآخر ١٠٠ طلب.
  Future<CourierDeleteResult> deleteCourierRow(String id) async {
    CourierDeleteResult fail(String error) {
      lastError = error;
      final message = error == 'session_expired'
          ? 'انتهت جلسة الدخول. اعمل خروج وادخل تاني وبعدها جرّب الحذف.'
          : error.isEmpty
              ? 'مقدرتش أمسح المندوب من السيرفر، جرب تاني.'
              : 'السيرفر رفض حذف المندوب: $error';
      return CourierDeleteResult(CourierDeleteStatus.failed, error: message);
    }

    if (id.isEmpty) return fail('no_row');
    try {
      if (!await ensureAdminSession()) return fail('session_expired');
      final ordersUri = Uri.parse('$supaUrl/rest/v1/orders').replace(queryParameters: {
        'select': 'id',
        'courier_id': 'eq.$id',
        'status': 'not.in.(delivered,cancelled)',
        'limit': '1',
      });
      final ordersRes = await http.get(ordersUri, headers: _headers).timeout(_timeout);
      if (ordersRes.statusCode != 200) {
        return fail('courier orders ${ordersRes.statusCode} ${utf8.decode(ordersRes.bodyBytes)}');
      }
      final openOrders = jsonDecode(utf8.decode(ordersRes.bodyBytes));
      if (openOrders is! List) return fail('courier orders invalid response');
      if (openOrders.isNotEmpty) {
        return const CourierDeleteResult(CourierDeleteStatus.hasOpenOrders);
      }

      final deleteUri = Uri.parse('$supaUrl/rest/v1/couriers').replace(queryParameters: {
        'id': 'eq.$id',
      });
      final deleteRes = await http.delete(deleteUri, headers: {
        ..._headers,
        'Prefer': 'return=representation',
      }).timeout(_timeout);
      if (deleteRes.statusCode >= 300) {
        return fail('couriers ${deleteRes.statusCode} ${utf8.decode(deleteRes.bodyBytes)}');
      }
      final deleted = jsonDecode(utf8.decode(deleteRes.bodyBytes));
      if (deleted is! List || deleted.isEmpty) return fail('no_row');
      return const CourierDeleteResult(CourierDeleteStatus.deleted);
    } catch (e) {
      return fail(e.toString());
    }
  }

  /// بينادي دالة على السيرفر (RPC). بيرجع الناتج أو null لو فشل.
  /// قايمة العملاء المسجلين — للداشبورد.
  Future<List<Map<String, dynamic>>?> adminCustomers() async {
    final r = await rpc('admin_customers', const {});
    if (r is Map && r['ok'] == true) {
      return ((r['customers'] as List?) ?? const []).cast<Map<String, dynamic>>();
    }
    return null;
  }

  /// التحقق من كود خصم على السيرفر.
  Future<Map<String, dynamic>?> couponCheck(String code, int subtotal) async {
    final r = await rpc('coupon_check', {'p_code': code, 'p_subtotal': subtotal});
    return r is Map ? r.cast<String, dynamic>() : null;
  }

  /// كوبونات الداشبورد
  Future<List<Map<String, dynamic>>?> adminCoupons() async {
    final r = await rpc('admin_coupons', const {});
    if (r is Map && r['ok'] == true) {
      return ((r['coupons'] as List?) ?? const []).cast<Map<String, dynamic>>();
    }
    return null;
  }

  Future<Map<String, dynamic>?> adminSaveCoupon(Map<String, dynamic> args) async {
    final r = await rpc('admin_save_coupon', args);
    return r is Map ? r.cast<String, dynamic>() : null;
  }

  Future<void> adminDeleteCoupon(String id) => rpc('admin_delete_coupon', {'p_id': id});

  /// رفع صورة منتج على مخزن الصور ويرجّع الرابط العام اللي التطبيق بيعرضه.
  Future<String?> uploadProductImage(List<int> bytes, String filename) async {
    try {
      final clean = filename.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final lower = clean.toLowerCase();
      // نوع المحتوى الصح: بعض المتصفحات بتحتاج image/* عشان تعرض الصورة
      final mime = lower.endsWith('.png')
          ? 'image/png'
          : lower.endsWith('.webp')
              ? 'image/webp'
              : 'image/jpeg';
      final path = 'p-${DateTime.now().millisecondsSinceEpoch}-$clean';
      final res = await http
          .post(Uri.parse('$supaUrl/storage/v1/object/products/$path'),
              headers: {
                'apikey': supaKey,
                'Authorization': 'Bearer $supaKey',
                'Content-Type': mime,
                'x-upsert': 'true',
              },
              body: bytes)
          .timeout(const Duration(seconds: 90));
      if (res.statusCode >= 300) {
        lastError = 'upload ${res.statusCode} ${utf8.decode(res.bodyBytes)}';
        return null;
      }
      return '$supaUrl/storage/v1/object/public/products/$path';
    } catch (e) {
      lastError = e.toString();
      return null;
    }
  }

  /// سبب فشل آخر رفع صورة، بالعربي، جاهز للعرض في نافذة القسم/المنتج.
  String uploadError() {
    final e = lastError ?? '';
    if (e.isEmpty) return 'مقدرتش أوصل للسيرفر، جرب تاني.';
    return e;
  }

  /// سبب فشل آخر كتابة من لوحة التحكم، بالعربي.
  String adminWriteError() {
    final e = lastError ?? '';
    if (e == 'session_expired') {
      return 'انتهت جلسة الدخول. اعمل خروج وادخل تاني وبعدها احفظ.';
    }
    if (e.contains('duplicate key') || e.contains('23505')) {
      return 'فيه حاجة بنفس الاسم موجودة بالفعل.';
    }
    if (e.isEmpty) return 'مقدرتش أحفظ على السيرفر، جرب تاني.';
    return 'السيرفر رفض الحفظ: $e';
  }

  /// صاحب المتجر بيطلع كود استرجاع للعميل اللي نسي كلمة السر.
  /// الكود مرة واحدة وبينتهي بعد نص ساعة، وصاحب المتجر ما بيعرفش كلمة السر النهائية.
  Future<Map<String, dynamic>?> adminIssueResetCode(String phone) async {
    final r = await rpc('admin_issue_reset_code', {'p_phone': phone});
    return r is Map ? r.cast<String, dynamic>() : null;
  }

  /// كود استلام آخر طلب اتعمل من الجهاز ده.
  String? lastClaimKey;


  /// أكواد استلام الطلبات محفوظة على الجهاز: بيفضل معاه بعد إعادة تحميل الصفحة،
  /// ومحتاجها عشان يقرأ موقع المندوب على طلبه هو بس.
  static const _claimsKey = 'order_claim_keys';

  Future<void> rememberClaim(int no, String key) async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_claimsKey) ?? '{}';
      final map = (jsonDecode(raw) as Map).cast<String, dynamic>();
      map['$no'] = key;
      await p.setString(_claimsKey, jsonEncode(map));
    } catch (_) {}
  }

  Future<String?> claimFor(int no) async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_claimsKey) ?? '{}';
      final map = (jsonDecode(raw) as Map).cast<String, dynamic>();
      final v = map['$no'];
      return v is String && v.isNotEmpty ? v : null;
    } catch (_) {
      return null;
    }
  }

  /// آخر موقع للمندوب على الطلب. بيرجع null لو مفيش موقع حي (لسه ما شاركش،
  /// أو آخر تحديث قديم، أو الطلب مش بتاع العميل ده).
  Future<Map<String, dynamic>?> livePosition(int no) async {
    try {
      final claim = await claimFor(no);
      final tok = customerApi.token;
      final key = (claim != null && claim.isNotEmpty)
          ? claim
          : ((tok != null && tok.isNotEmpty) ? tok : null);
      final r = await rpc('order_position', {'p_order': 'HH-$no', 'p_key': key});
      if (r is Map && r['ok'] == true && r['live'] == true) {
        return r.cast<String, dynamic>();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static String _newClaimKey() {
    final rnd = Random.secure();
    final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  Future<dynamic> rpc(String fn, Map<String, dynamic> args) async {
    try {
      if (fn.startsWith('admin_') && !await ensureAdminSession()) {
        return {'ok': false, 'error': 'session_expired'};
      }
      final res = await http
          .post(Uri.parse('$supaUrl/rest/v1/rpc/$fn'), headers: _headers, body: jsonEncode(args))
          .timeout(_timeout);
      if (res.statusCode >= 300) {
        lastError = '$fn ${res.statusCode} ${utf8.decode(res.bodyBytes)}';
        return null;
      }
      return jsonDecode(utf8.decode(res.bodyBytes));
    } catch (e) {
      lastError = e.toString();
      return null;
    }
  }

  /// إسناد الطلب لمندوب + تحويل حالته لـ«مع المندوب» في خطوة واحدة.
  Future<bool> assignCourier(int no, String courierId) async {
    final ok = await _write('orders?order_number=eq.HH-$no', method: 'PATCH', body: {
      'courier_id': courierId,
      'status': 'on_the_way',
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
    try {
      final rows = await http
          .get(Uri.parse('$supaUrl/rest/v1/orders?select=id&order_number=eq.HH-$no'), headers: _headers)
          .timeout(_timeout);
      if (rows.statusCode == 200) {
        final list = jsonDecode(utf8.decode(rows.bodyBytes)) as List;
        if (list.isNotEmpty) {
          final id = (list.first as Map<String, dynamic>)['id'];
          await http
              .post(Uri.parse('$supaUrl/rest/v1/order_status_history'),
                  headers: {..._headers, 'Prefer': 'return=minimal'},
                  body: jsonEncode([
                    {'order_id': id, 'status': 'on_the_way', 'note': 'الطلب اتسند لمندوب'}
                  ]))
              .timeout(_timeout);
        }
      }
    } catch (_) {}
    return ok;
  }

  /// الأدمن بيحدد/يعيد ضبط كلمة سر المندوب (المخزّنة مشفّرة على السيرفر).
  Future<bool> setCourierPassword(String courierId, String password) async {
    final r = await rpc('admin_set_courier_password', {'p_courier_id': courierId, 'p_password': password});
    return r == true;
  }

  /// بيانات التتبع الحقيقية للطلب عن طريق دالة order_track:
  /// الحالة والمندوب وسجل المراحل، لأصحاب الطلب بس (كود الاستلام أو توكن الحساب).
  Future<TrackingInfo?> trackInfo(int no) async {
    try {
      final claim = await claimFor(no);
      final tok = customerApi.token;
      final key = (claim != null && claim.isNotEmpty)
          ? claim
          : ((tok != null && tok.isNotEmpty) ? tok : null);
      final r = await rpc('order_track', {'p_order': 'HH-$no', 'p_key': key});
      if (r is! Map || r['ok'] != true) return null;
      final st = (r['status'] ?? '').toString();
      final driver = (r['courier_name'] ?? '').toString();
      final phone = (r['courier_phone'] ?? '').toString();
      final created = DateTime.tryParse((r['created_at'] ?? '').toString())?.toLocal();
      final hist = <String, String>{};
      final raw = r['history'];
      if (raw is List) {
        for (final h in raw) {
          final hm = h as Map;
          final hs = (hm['status'] ?? '').toString();
          final ht = DateTime.tryParse((hm['created_at'] ?? '').toString())?.toLocal();
          if (hs.isNotEmpty && ht != null) hist[hs] = _clock(ht);
        }
      }
      final delivered = st == 'delivered';
      var stage = 0;
      if (st == 'confirmed' || st == 'preparing') stage = 1;
      if (st == 'on_the_way') stage = 3;
      if (delivered) stage = 4;
      final mins = created == null ? 0 : DateTime.now().difference(created).inMinutes;
      final eta = delivered ? 0 : (34 - mins).clamp(3, 34);
      final steps = <TrackStep>[
        TrackStep('تم استلام الطلب', 'طلبك وصلنا وبدأنا تجهيزه', true,
            hist['pending'] ?? (created == null ? '' : _clock(created))),
        TrackStep('جاري التحضير', 'بنجهز الأصناف من الفرع', stage >= 1,
            hist['preparing'] ?? hist['confirmed'] ?? ''),
        TrackStep('مع المندوب', 'المندوب استلم الطلب', stage >= 2, hist['on_the_way'] ?? ''),
        TrackStep('في الطريق إليك', 'المندوب في الطريق لعنوانك', stage >= 3, hist['on_the_way'] ?? ''),
        TrackStep('تم التوصيل', 'وصل طلبك بالهنا والشفا', delivered, hist['delivered'] ?? ''),
      ];
      return TrackingInfo(
        etaMinutes: eta,
        status: arStatus(st),
        steps: steps,
        driver: driver.isEmpty ? 'لسه ما اتحددش' : driver,
        driverPhone: phone,
        vehicle: 'مندوب هايبر هوم',
        delivered: delivered,
      );
    } catch (_) {
      return null;
    }
  }

  static String _clock(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'ص' : 'م'}';
  }

  static String arStatus(String s) {
    switch (s) {
      case 'delivered':
        return 'تم التوصيل';
      case 'cancelled':
        return 'ملغي';
      case 'on_the_way':
        return 'في الطريق';
      case 'preparing':
        return 'جاري التحضير';
      case 'confirmed':
        return 'جاري التحضير';
      default:
        return 'جديد';
    }
  }

  /// ترجمة حالة اللوحة (عربي) لحالة قاعدة البيانات (إنجليزي).
  ///
  /// بترجع null لو النص مش معروف، ومحدش يكتب حاجة ساعتها. قبل كده كانت
  /// بترجع 'pending' لأي نص مش معروف، وأسماء الحالات في اللوحة نفسها
  /// ('تم التسليم' و'مع المندوب') مكانتش معروفة هنا، فضغط أي واحدة منهم
  /// كان بيرجّع الطلب لـ«جديد» على السيرفر.
  static String? enStatus(String s) {
    switch (s.trim()) {
      case 'جديد':
        return 'pending';
      case 'جاري التحضير':
        return 'preparing';
      case 'مع المندوب':
        return 'on_the_way';
      case 'في الطريق':
        return 'on_the_way';
      case 'تم التسليم':
        return 'delivered';
      case 'ملغي':
        return 'cancelled';
      // أسماء قديمة لسه ظاهرة في طلبات من نسخ أقدم
      case 'قيد التوصيل':
        return 'on_the_way';
      case 'تم التوصيل':
        return 'delivered';
      default:
        return null;
    }
  }
}

/// نسخة السيرفر من واجهة الطلبات، وبتقع على النسخة المحلية لو الشبكة فشلت.
class RemoteOrdersApi implements OrdersApi {
  final Remote r;
  final LocalOrdersApi _local = LocalOrdersApi();
  RemoteOrdersApi(this.r);

  @override
  Future<Map<int, String>> statuses() async {
    // حالات الطلبات بقت بجلسة العميل نفسه: دالة customer_orders بترجّع طلباته
    // هو بس (رقم الطلب، الحالة، الإجمالي، التاريخ). مفيش قراءة عامة لجدول
    // الطلبات هنا، عشان القفل قفلها وماينفعش ترجع.
    final rows = await customerApi.orders();
    final out = <int, String>{};
    for (final row in rows) {
      final no = int.tryParse(RegExp(r'\d+').stringMatch('${row['order_number']}') ?? '');
      if (no == null) continue;
      out[no] = Remote.arStatus('${row['status']}');
    }
    if (out.isNotEmpty) return out;
    return _local.statuses();
  }

  @override
  Future<void> setStatus(int no, String status) async {
    // المخزن المحلي بيتكتب بس لو السيرفر قبل، عشان شاشة التتبع ما توريش
    // حالة مش موجودة في قاعدة البيانات.
    final err = await r.setStatus(no, status);
    if (err == null) await _local.setStatus(no, status);
  }
}

/// نسخة السيرفر من التتبع: بتقرأ حالة الطلب والمندوب من قاعدة البيانات،
/// وبتقع على المحاكاة المحلية لو الشبكة فشلت.
class RemoteTrackingApi implements TrackingApi {
  final Remote r;
  final LocalTrackingApi _local = LocalTrackingApi();
  RemoteTrackingApi(this.r);

  @override
  Future<TrackingInfo> track(int orderNo, DateTime placedAt, bool delivered) async {
    final t = await r.trackInfo(orderNo);
    if (t != null) return t;
    return _local.track(orderNo, placedAt, delivered);
  }
}

final Remote remote = Remote();
