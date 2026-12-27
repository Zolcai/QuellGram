import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app.dart';
import 'core/data/app_database.dart';
import 'core/security/crypto_service.dart';
import 'core/security/security_controller.dart';
import 'core/services/notification_service.dart';
import 'core/state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Explicitly allow rotation in all directions on Android & iOS.
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  await NotificationService.instance.init();

  final prefs = await SharedPreferences.getInstance();
  final db = await AppDatabase.open();
  final crypto = CryptoService();
  final security = SecurityController(crypto: crypto, prefs: prefs);
  final appState = AppState(
    db: db,
    prefs: prefs,
    crypto: crypto,
    security: security,
  );
  await appState.init();

  runApp(GroveApp(appState: appState));
}
