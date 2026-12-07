import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// حساب العميل. دلوقتي محفوظ على الجهاز بس.
class Account {
  final String name;
  final String phone;
  final int points;
  final String since;
  /// العنوان اللي بيتحفظ بعد أول طلب، عشان الطلب اللي بعده ميلوش تاني.
  final String address;

  const Account({
    required this.name,
    required this.phone,
    this.points = 0,
    this.since = '',
    this.address = '',
  });

  Account copyWith({String? name, int? points, String? address}) => Account(
        name: name ?? this.name,
        phone: phone,
        points: points ?? this.points,
        since: since,
        address: address ?? this.address,
      );

  Map<String, dynamic> toJson() =>
      {'name': name, 'phone': phone, 'points': points, 'since': since, 'address': address};

  factory Account.fromJson(Map<String, dynamic> j) => Account(
        name: (j['name'] ?? '') as String,
        phone: (j['phone'] ?? '') as String,
        points: (j['points'] as num?)?.toInt() ?? 0,
        since: (j['since'] ?? '') as String,
        address: (j['address'] ?? '') as String,
      );
}

/// العقد اللي التطبيق بيتكلم بيه. عشان تربط سيرفر حقيقي: اعمل كلاس جديد بيطبق
/// AuthApi، وغيّر سطر `AuthApi authApi = LocalAuthApi();` اللي تحت وبس.
abstract class AuthApi {
  Future<List<Account>> accounts();
  Future<Account?> session();
  Future<Account> signUp({required String name, required String phone});
  Future<Account> signIn({required String phone});
  Future<void> signOut();
  Future<void> save(Account a);
}

class LocalAuthApi implements AuthApi {
  static const _kAccounts = 'hh_accounts_v1';
  static const _kSession = 'hh_session_v1';

  Future<SharedPreferences> get _sp => SharedPreferences.getInstance();

  @override
  Future<List<Account>> accounts() async {
    final sp = await _sp;
    final raw = sp.getString(_kAccounts);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list.map((e) => Account.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<void> _write(List<Account> list) async {
    final sp = await _sp;
    await sp.setString(_kAccounts, jsonEncode(list.map((a) => a.toJson()).toList()));
  }

  @override
  Future<Account?> session() async {
    final sp = await _sp;
    final phone = sp.getString(_kSession);
    if (phone == null) return null;
    for (final a in await accounts()) {
      if (a.phone == phone) return a;
    }
    return null;
  }

  @override
  Future<Account> signUp({required String name, required String phone}) async {
    final list = await accounts();
    final i = list.indexWhere((a) => a.phone == phone);
    final acc = Account(
      name: name,
      phone: phone,
      since: i >= 0 ? list[i].since : _today(),
      points: i >= 0 ? list[i].points : 0,
    );
    if (i >= 0) {
      list[i] = acc;
    } else {
      list.add(acc);
    }
    await _write(list);
    final sp = await _sp;
    await sp.setString(_kSession, phone);
    return acc;
  }

  @override
  Future<Account> signIn({required String phone}) async {
    for (final a in await accounts()) {
      if (a.phone == phone) {
        final sp = await _sp;
        await sp.setString(_kSession, phone);
        return a;
      }
    }
    throw Exception('no-account');
  }

  @override
  Future<void> signOut() async {
    final sp = await _sp;
    await sp.remove(_kSession);
  }

  @override
  Future<void> save(Account a) async {
    final list = await accounts();
    final i = list.indexWhere((x) => x.phone == a.phone);
    if (i >= 0) {
      list[i] = a;
    } else {
      list.add(a);
    }
    await _write(list);
  }

  static String _today() {
    final d = DateTime.now();
    const months = ['يناير','فبراير','مارس','أبريل','مايو','يونيو','يوليو','أغسطس','سبتمبر','أكتوبر','نوفمبر','ديسمبر'];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }
}

AuthApi authApi = LocalAuthApi();
