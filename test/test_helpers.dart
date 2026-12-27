import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:grove_app/core/data/app_database.dart';
import 'package:grove_app/core/security/crypto_service.dart';
import 'package:grove_app/core/security/security_controller.dart';
import 'package:grove_app/core/state/app_state.dart';
import 'package:grove_app/core/theme/grove_theme.dart';

Future<AppState> createTestAppState() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final db = await AppDatabase.open(inMemory: true);
  final crypto = CryptoService(pbkdf2Iterations: 2000);
  final security = SecurityController(crypto: crypto, prefs: prefs);
  final state = AppState(
    db: db,
    prefs: prefs,
    crypto: crypto,
    security: security,
  );
  await state.init();
  return state;
}

Widget wrapWithApp(AppState state, Widget child, {bool isDark = true}) {
  return ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: GroveTheme.buildTheme(isDark: isDark),
      home: child,
    ),
  );
}
