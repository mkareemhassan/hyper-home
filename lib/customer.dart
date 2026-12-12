import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'remote.dart' show supaUrl, supaKey;

/// عنوان توصيل محفوظ على السيرفر لحساب العميل.
class CustomerAddress {
  final String id;
  final String label;
  final String address;
  final double? lat;
  final double? lng;
  final bool isDefault;

  const CustomerAddress({
    required this.id,
    required this.label,
    required this.address,
    this.lat,
    this.lng,
    this.isDefault = false,
  });

  factory CustomerAddress.fromJson(Map<String, dynamic> j) => CustomerAddress(
        id: (j['id'] ?? '').toString(),
        label: (j['label'] ?? 'المنزل').toString(),
        address: (j['address'] ?? '').toString(),
        lat: (j['lat'] as num?)?.toDouble(),
        lng: (j['lng'] as num?)?.toDouble(),
        isDefault: j['is_default'] == true,
      );
}

/// حساب العميل على السيرفر: رقم الموبايل + كلمة سر، من غير رسائل SMS.
/// كل النداءات بترجع خريطة فيها ok و error (لو فيه مشكلة) عشان الشاشات تعرضها.
class CustomerApi {
  static const _kToken = 'hh_customer_token_v1';

  static const Map<String, String> _headers = {
    'apikey': supaKey,
    'Authorization': 'Bearer $supaKey',
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  String? token;

  Future<Map<String, dynamic>> _rpc(String fn, Map<String, dynamic> args) async {
    try {
      final res = await http
          .post(Uri.parse('$supaUrl/rest/v1/rpc/$fn'), headers: _headers, body: jsonEncode(args))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode >= 300) {
        return {'ok': false, 'error': 'مشكلة في الاتصال بالسيرفر (${res.statusCode})'};
      }
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      return body is Map<String, dynamic> ? body : {'ok': false};
    } catch (_) {
      return {'ok': false, 'error': 'مفيش اتصال بالسيرفر، جرب تاني'};
    }
  }

  Future<String?> restore() async {
    token = (await SharedPreferences.getInstance()).getString(_kToken);
    return token;
  }

  Future<void> _keep(String? t) async {
    token = t;
    final sp = await SharedPreferences.getInstance();
    if (t == null || t.isEmpty) {
      await sp.remove(_kToken);
    } else {
      await sp.setString(_kToken, t);
    }
  }

  Future<Map<String, dynamic>> signUp({
    required String name,
    required String phone,
    required String password,
  }) async {
    final r = await _rpc('customer_signup', {
      'p_phone': phone,
      'p_password': password,
      'p_name': name,
    });
    if (r['ok'] == true) await _keep(r['token']?.toString());
    return r;
  }

  Future<Map<String, dynamic>> signIn({required String phone, required String password}) async {
    final r = await _rpc('customer_login', {'p_phone': phone, 'p_password': password});
    if (r['ok'] == true) await _keep(r['token']?.toString());
    return r;
  }

  Future<void> signOut() async {
    if ((token ?? '').isNotEmpty) {
      await _rpc('customer_logout', {'p_token': token});
    }
    await _keep(null);
  }

  /// حذف الحساب نهائياً من جوه التطبيق: بنأكد كلمة السر، والسيرفر بيشيل البيانات الشخصية.
  Future<Map<String, dynamic>> deleteAccount(String password) async {
    if ((token ?? '').isEmpty) return {'ok': false, 'error': 'مش مسجل دخول'};
    final r = await _rpc('customer_delete_account', {'p_token': token, 'p_password': password});
    if (r['ok'] == true) await _keep(null);
    return r;
  }

  Future<Map<String, dynamic>> me() async {
    if ((token ?? '').isEmpty) return {'ok': false};
    return _rpc('customer_me', {'p_token': token});
  }

  /// استرجاع كلمة السر بكود من المتجر: الرقم + الكود + كلمة سر جديدة.
  /// الكود بيشتغل مرة واحدة وبينتهي بعد نص ساعة.
  Future<Map<String, dynamic>> resetWithCode({
    required String phone,
    required String code,
    required String newPassword,
  }) {
    return _rpc('customer_reset_with_code', {
      'p_phone': phone,
      'p_code': code,
      'p_new': newPassword,
    });
  }

  Future<Map<String, dynamic>> changePassword(String oldPass, String newPass) async {
    if ((token ?? '').isEmpty) return {'ok': false, 'error': 'ادخل تاني'};
    return _rpc('customer_change_password', {
      'p_token': token,
      'p_old': oldPass,
      'p_new': newPass,
    });
  }

  Future<List<CustomerAddress>> addresses() async {
    if ((token ?? '').isEmpty) return const [];
    final r = await _rpc('customer_addresses', {'p_token': token});
    final raw = r['addresses'];
    if (raw is! List) return const [];
    return raw
        .map((e) => CustomerAddress.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<Map<String, dynamic>> addAddress({
    required String address,
    String label = 'المنزل',
    double? lat,
    double? lng,
    bool isDefault = false,
  }) async {
    if ((token ?? '').isEmpty) return {'ok': false, 'error': 'ادخل تاني'};
    return _rpc('customer_add_address', {
      'p_token': token,
      'p_address': address,
      'p_label': label,
      'p_lat': lat,
      'p_lng': lng,
      'p_default': isDefault,
    });
  }

  Future<void> deleteAddress(String id) async {
    if ((token ?? '').isEmpty) return;
    await _rpc('customer_delete_address', {'p_token': token, 'p_id': id});
  }

  Future<void> setDefaultAddress(String id) async {
    if ((token ?? '').isEmpty) return;
    await _rpc('customer_set_default_address', {'p_token': token, 'p_id': id});
  }

  /// سجل الطلبات من السيرفر. بيرجع قائمة خام، والـ AppState بيحولها لـ Order.
  Future<List<Map<String, dynamic>>> orders() async {
    if ((token ?? '').isEmpty) return const [];
    final r = await _rpc('customer_orders', {'p_token': token});
    final raw = r['orders'];
    if (raw is! List) return const [];
    return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
}

CustomerApi customerApi = CustomerApi();
