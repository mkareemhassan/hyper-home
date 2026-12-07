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

Map<String, String> get _headers => const {
      'apikey': supaKey,
      'Authorization': 'Bearer $supaKey',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

class Remote {
  /// هل البيانات المعروضة حالياً جاية من السيرفر فعلاً؟
  bool live = false;
  String? lastError;
  final Map<String, String> _uuidByCode = {};

  String? uuidOf(String code) => _uuidByCode[code];

  Future<bool> init() async {
    final ok = await loadCatalog();
    if (ok) {
      ordersApi = RemoteOrdersApi(this);
      trackingApi = RemoteTrackingApi(this);
    }
    return ok;
  }

  /// يقرأ الأقسام والمنتجات من قاعدة البيانات. بيرجع false لو فشل.
  Future<bool> loadCatalog() async {
    try {
      final cRes = await http
          .get(Uri.parse('$supaUrl/rest/v1/categories?select=name,image&order=sort_order.asc'),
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

      final newCats = <Cat>[];
      for (final c in cList) {
        final m = c as Map<String, dynamic>;
        final name = (m['name'] ?? '').toString();
        if (name.isEmpty) continue;
        newCats.add(Cat(name, (m['image'] ?? '').toString()));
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

      if (newProducts.isEmpty) throw 'empty catalog';

      cats = newCats.isEmpty ? catsSeed : newCats;
      products = newProducts;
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
      app.refresh();
      return false;
    }
  }

  /// بيسجّل الطلب في قاعدة البيانات. بيرجع رقم الطلب الحقيقي أو null لو فشل.
  Future<String?> pushOrder(Order o,
      {String? customerName, String? phone, String? address, String? couponCode, int discount = 0}) async {
    try {
      // رقم الطلب بيتولد من السيرفر مش من عدّاد الموبايل: الترقيم المحلي كان
      // بيصطدم بأرقام موجودة، فالسيرفر بيرفض الطلب والطلب يفضل على الجهاز بس.
      var nextNo = o.no;
      var orderNumber = 'HH-$nextNo';
      try {
        final r = await http
            .get(Uri.parse('$supaUrl/rest/v1/orders?select=order_number'), headers: _headers)
            .timeout(_timeout);
        if (r.statusCode == 200) {
          for (final row in jsonDecode(utf8.decode(r.bodyBytes)) as List) {
            final n = int.tryParse(
                    RegExp(r'\d+').stringMatch('${(row as Map)['order_number']}') ?? '') ??
                0;
            if (n > nextNo) nextNo = n;
          }
          orderNumber = 'HH-$nextNo';
        }
      } catch (_) {}
      final items = <Map<String, dynamic>>[];
      for (final l in o.lines) {
        items.add({
          'product_id': _uuidByCode[l.p.id],
          'product_name': l.p.name,
          'unit_price': l.p.price,
          'quantity': l.qty,
        });
      }
      // مفتاح عشوائي للطلب: بيخلّي الحساب يقدر يربط الطلب بيه بس،
      // فمفيش حد يقدر ياخد طلب غيره بمجرد ما يعرف رقمه.
      final claimKey = _newClaimKey();
      lastClaimKey = claimKey;
      final body = {
        'order_number': orderNumber,
        'claim_key': claimKey,
        'customer_name': (customerName == null || customerName.isEmpty) ? 'عميل هايبر هوم' : customerName,
        'customer_phone': (phone == null || phone.isEmpty) ? '01000000000' : phone,
        'address': (address == null || address.isEmpty) ? 'بني سويف' : address,
        'payment_method': app.payment,
        'subtotal': o.total + discount,
        'delivery_fee': 0,
        'discount': discount,
        'total': o.total,
        'status': 'pending',
        if (couponCode != null && couponCode.isNotEmpty) 'coupon_code': couponCode,
      };
      http.Response? res;
      for (var attempt = 0; attempt < 8; attempt++) {
        body['order_number'] = orderNumber;
        res = await http
            .post(Uri.parse('$supaUrl/rest/v1/orders'),
                headers: {..._headers, 'Prefer': 'return=representation'}, body: jsonEncode(body))
            .timeout(_timeout);
        if (res.statusCode < 300) break;
        if (res.statusCode == 409) {
          nextNo++;
          orderNumber = 'HH-$nextNo';
          continue;
        }
        break;
      }
      if (res == null || res.statusCode >= 300) {
        lastError = 'order ${res?.statusCode} ${utf8.decode(res?.bodyBytes ?? const <int>[])}';
        return null;
      }
      final row = (jsonDecode(utf8.decode(res.bodyBytes)) as List).first as Map<String, dynamic>;
      final id = (row['id'] ?? '').toString();

      // الكوبون بيتحسب مرة واحدة على السيرفر بعد نجاح الطلب.
      if (couponCode != null && couponCode.isNotEmpty) {
        await rpc('coupon_use', {'p_code': couponCode});
      }

      // لو العميل داخل بحسابه، الطلب بيتبع حسابه. الزائر ما بيربطش طلبه بأي حساب.
      final tok = customerApi.token;
      if ((tok ?? '').isNotEmpty) {
        await rpc('customer_claim_order', {
          'p_token': tok,
          'p_order_number': orderNumber,
          'p_claim_key': claimKey,
        });
      }

      // الأصناف وحالة الطلب
      try {
        final itemsBody = items.map((i) => {...i, 'order_id': id}).toList();
        await http
            .post(Uri.parse('$supaUrl/rest/v1/order_items'),
                headers: {..._headers, 'Prefer': 'return=minimal'}, body: jsonEncode(itemsBody))
            .timeout(_timeout);
      } catch (_) {}
      try {
        await http
            .post(Uri.parse('$supaUrl/rest/v1/order_status_history'),
                headers: {..._headers, 'Prefer': 'return=minimal'},
                body: jsonEncode([
                  {'order_id': id, 'status': 'pending', 'note': 'الطلب اتعمل من التطبيق'}
                ]))
            .timeout(_timeout);
      } catch (_) {}
      return orderNumber;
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

  Future<void> setStatus(int no, String status) async {
    try {
      await http
          .patch(Uri.parse('$supaUrl/rest/v1/orders?order_number=eq.HH-$no'),
              headers: {..._headers, 'Prefer': 'return=minimal'},
              body: jsonEncode({'status': enStatus(status), 'updated_at': DateTime.now().toUtc().toIso8601String()}))
          .timeout(_timeout);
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
                    {'order_id': id, 'status': enStatus(status), 'note': 'تحديث من لوحة التحكم'}
                  ]))
              .timeout(_timeout);
        }
      }
    } catch (_) {}
  }


  // ===================== لوحة التحكم =====================

  Future<Map<String, dynamic>?> adminLoad() async {
    try {
      final catRes = await http
          .get(Uri.parse('$supaUrl/rest/v1/categories?select=name,image&order=sort_order.asc'), headers: _headers)
          .timeout(_timeout);
      final proRes = await http
          .get(
              Uri.parse('$supaUrl/rest/v1/products?select=id,code,name,price,old_price,unit,description,image,stock,is_active,categories(name)&order=code.asc'),
              headers: _headers)
          .timeout(_timeout);
      final couRes = await http
          .get(Uri.parse('$supaUrl/rest/v1/couriers?select=id,name,phone,username,status&order=created_at.asc'), headers: _headers)
          .timeout(_timeout);
      final ordRes = await http
          .get(
              Uri.parse('$supaUrl/rest/v1/orders?select=order_number,customer_name,customer_phone,address,created_at,total,status,couriers(name),order_items(quantity)&order=created_at.desc&limit=100'),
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
      };
    } catch (e) {
      lastError = e.toString();
      return null;
    }
  }

  Future<bool> _write(String path, {String method = 'POST', Object? body, String prefer = 'return=minimal'}) async {
    try {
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

  Future<bool> saveProductRow({String? code, required Map<String, dynamic> row}) async {
    if (code == null || code.isEmpty) return _write('products', body: row);
    return _write('products?code=eq.${Uri.encodeComponent(code)}', method: 'PATCH', body: row);
  }

  Future<bool> deleteProductRow(String code) => _write('products?code=eq.${Uri.encodeComponent(code)}', method: 'DELETE');

  Future<bool> addCategoryRow(String name, String image) =>
      _write('categories', body: {'name': name, 'image': image});

  Future<bool> deleteCategoryRow(String name) =>
      _write('categories?name=eq.${Uri.encodeComponent(name)}', method: 'DELETE');

  /// دخول لوحة التحكم بحساب حقيقي على Supabase Auth.
  Future<bool> adminSignIn(String email, String password) async {
    try {
      final r = await http
          .post(Uri.parse('$supaUrl/auth/v1/token?grant_type=password'),
              headers: const {'apikey': supaKey, 'Content-Type': 'application/json'},
              body: jsonEncode({'email': email, 'password': password}))
          .timeout(_timeout);
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<bool> saveCourierRow({String? id, required Map<String, dynamic> row}) async {
    if (id == null || id.isEmpty) return _write('couriers', body: row);
    return _write('couriers?id=eq.$id', method: 'PATCH', body: row);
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
          .timeout(const Duration(seconds: 30));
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

  /// بيانات التتبع الحقيقية للطلب: الحالة من السيرفر، المندوب المسند عليه
  /// (باسمه ورقمه)، وتوقيتات المراحل من سجل الحالة.
  Future<TrackingInfo?> trackInfo(int no) async {
    try {
      final res = await http
          .get(
              Uri.parse('$supaUrl/rest/v1/orders?select=status,created_at,couriers(name,phone),order_status_history(status,created_at)&order_number=eq.HH-$no'),
              headers: _headers)
          .timeout(_timeout);
      if (res.statusCode != 200) return null;
      final list = jsonDecode(utf8.decode(res.bodyBytes)) as List;
      if (list.isEmpty) return null;
      final m = list.first as Map<String, dynamic>;
      final st = (m['status'] ?? '').toString();
      final cou = m['couriers'] is Map ? (m['couriers'] as Map) : const <String, dynamic>{};
      final driver = (cou['name'] ?? '').toString();
      final phone = (cou['phone'] ?? '').toString();
      final created = DateTime.tryParse((m['created_at'] ?? '').toString())?.toLocal();
      final hist = <String, String>{};
      final raw = m['order_status_history'];
      if (raw is List) {
        for (final h in raw) {
          final hm = h as Map<String, dynamic>;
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

  static String enStatus(String s) {
    if (s.contains('تم التوصيل')) return 'delivered';
    if (s.contains('ملغي')) return 'cancelled';
    if (s.contains('الطريق') || s.contains('قيد التوصيل')) return 'on_the_way';
    if (s.contains('تحضير')) return 'preparing';
    return 'pending';
  }
}

/// نسخة السيرفر من واجهة الطلبات، وبتقع على النسخة المحلية لو الشبكة فشلت.
class RemoteOrdersApi implements OrdersApi {
  final Remote r;
  final LocalOrdersApi _local = LocalOrdersApi();
  RemoteOrdersApi(this.r);

  @override
  Future<Map<int, String>> statuses() async {
    final m = await r.statuses();
    if (m.isEmpty) return _local.statuses();
    return m;
  }

  @override
  Future<void> setStatus(int no, String status) async {
    await r.setStatus(no, status);
    await _local.setStatus(no, status);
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
