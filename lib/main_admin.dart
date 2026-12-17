import 'dart:async';
import 'package:flutter/material.dart';
import 'admin.dart';
import 'remote.dart';
import 'state.dart';

/// لوحة التحكم على الويب (/admin/). نقطة بداية لوحدها، ومفيها أي كود من المتجر.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await app.initAuth();
  unawaited(remote.init());
  unawaited(remote.recordVisit());
  runApp(const AdminApp());
}
