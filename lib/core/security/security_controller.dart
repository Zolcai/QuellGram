import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'crypto_service.dart';

/// Manages PIN lifecycle, in-memory unlocked DEK, and optional biometric auth.
///
/// NOTE: Never stores a plaintext PIN anywhere. Only stores the salted PBKDF2
/// verifier + AES-256-GCM wrapped DEK ([PinRecord]).
class SecurityController extends ChangeNotifier {
  SecurityController({
    required this.crypto,
    required this.prefs,
    FlutterSecureStorage? secureStorage,
    LocalAuthentication? localAuth,
  })  : _secureStorage = secureStorage ?? const FlutterSecureStorage(),
        _localAuth = localAuth ?? LocalAuthentication();

  static const _pinRecordKey = 'grove_pin_record_v1';

  final CryptoService crypto;
  final SharedPreferences prefs;
  final FlutterSecureStorage _secureStorage;
  final LocalAuthentication _localAuth;

  PinRecord? _pinRecord;
  List<int>? _dek;
  bool _hiddenAreaUnlocked = false;
  bool _loaded = false;

  bool get isLoaded => _loaded;
  bool get hasPin => _pinRecord != null;
  bool get isDekUnlocked => _dek != null;
  bool get isHiddenAreaUnlocked => _hiddenAreaUnlocked && _dek != null;
  List<int>? get dek => _dek;
  String? get rawPinRecordJson => _pinRecord?.encode();

  Future<void> load() async {
    String? raw;
    try {
      raw = await _secureStorage.read(key: _pinRecordKey);
    } catch (_) {
      raw = null;
    }
    raw ??= prefs.getString(_pinRecordKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        _pinRecord = PinRecord.decode(raw);
      } catch (_) {
        _pinRecord = null;
      }
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _persistRecord(PinRecord record) async {
    final encoded = record.encode();
    try {
      await _secureStorage.write(key: _pinRecordKey, value: encoded);
    } catch (_) {
      // Fallback for desktop/test environments without a system keyring.
    }
    await prefs.setString(_pinRecordKey, encoded);
    _pinRecord = record;
  }

  /// Restores a PIN record imported from an encrypted backup.
  Future<void> restorePinRecordJson(String? json) async {
    if (json == null || json.isEmpty) return;
    try {
      final rec = PinRecord.decode(json);
      await _persistRecord(rec);
      _dek = null;
      _hiddenAreaUnlocked = false;
      notifyListeners();
    } catch (_) {}
  }

  /// First-use PIN setup. Unlocks the session DEK immediately.
  Future<void> setupPin(String pin) async {
    final result = await crypto.setupPin(pin);
    await _persistRecord(result.record);
    _dek = result.dek;
    notifyListeners();
  }

  /// Verifies [pin]. Returns true and caches DEK in memory on success.
  Future<bool> verifyPin(String pin, {bool unlockHiddenArea = false}) async {
    final record = _pinRecord;
    if (record == null) return false;
    final unlocked = await crypto.verifyPin(pin, record);
    if (unlocked == null) return false;
    _dek = unlocked;
    if (unlockHiddenArea) {
      _hiddenAreaUnlocked = true;
    }
    notifyListeners();
    return true;
  }

  /// Changes the PIN by re-wrapping the existing DEK without losing notes.
  Future<bool> changePin({
    required String oldPin,
    required String newPin,
  }) async {
    final record = _pinRecord;
    if (record == null) return false;
    final updated = await crypto.changePin(
      oldPin: oldPin,
      newPin: newPin,
      currentRecord: record,
    );
    if (updated == null) return false;
    await _persistRecord(updated);
    _dek = await crypto.verifyPin(newPin, updated);
    notifyListeners();
    return true;
  }

  /// Immediately locks the Hidden Notes area. Call on leaving or backgrounding.
  void lockHiddenArea() {
    if (_hiddenAreaUnlocked) {
      _hiddenAreaUnlocked = false;
      notifyListeners();
    }
  }

  /// Checks whether device biometrics can be used for locked notes.
  Future<bool> canUseBiometrics() async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return false;
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final supported = await _localAuth.isDeviceSupported();
      return canCheck && supported;
    } catch (_) {
      return false;
    }
  }

  /// Attempts biometric verification for locked notes (requires DEK already
  /// available in memory from a prior PIN unlock in the current session, or
  /// prompts user to enter PIN once after cold launch).
  Future<bool> authenticateWithBiometrics() async {
    if (!isDekUnlocked) return false;
    try {
      return await _localAuth.authenticate(
        localizedReason: 'Unlock your protected note',
        biometricOnly: true,
      );
    } catch (_) {
      return false;
    }
  }
}
