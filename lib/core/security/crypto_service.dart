import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';

/// Cryptographic bundle stored when a user sets up or changes their PIN.
/// Contains NO plaintext PIN anywhere.
class PinRecord {
  const PinRecord({
    required this.saltB64,
    required this.verifierB64,
    required this.wrappedDekB64,
    required this.iterations,
  });

  final String saltB64;
  final String verifierB64;
  final String wrappedDekB64;
  final int iterations;

  Map<String, dynamic> toJson() => {
        'salt': saltB64,
        'verifier': verifierB64,
        'wrappedDek': wrappedDekB64,
        'iterations': iterations,
      };

  String encode() => jsonEncode(toJson());

  factory PinRecord.fromJson(Map<String, dynamic> j) => PinRecord(
        saltB64: j['salt'] as String,
        verifierB64: j['verifier'] as String,
        wrappedDekB64: j['wrappedDek'] as String,
        iterations: (j['iterations'] as num?)?.toInt() ?? 100000,
      );

  factory PinRecord.decode(String raw) =>
      PinRecord.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

/// Pure-Dart cryptographic service using PBKDF2-HMAC-SHA256 + AES-256-GCM.
///
/// Architecture:
/// - Random 256-bit Data Encryption Key (DEK) encrypts locked & hidden notes.
/// - PIN derives a 256-bit Key Encryption Key (KEK) via PBKDF2 with random salt.
/// - Changing the PIN re-wraps the existing DEK with the new KEK so notes stay
///   readable without needing to re-encrypt every note row.
class CryptoService {
  CryptoService({this.pbkdf2Iterations = 60000});

  final int pbkdf2Iterations;
  final AesGcm _aesGcm = AesGcm.with256bits();
  final Random _rng = Random.secure();

  List<int> _randomBytes(int length) =>
      List<int>.generate(length, (_) => _rng.nextInt(256));

  Future<List<int>> _deriveKeyBytes({
    required String secret,
    required List<int> salt,
    required int iterations,
  }) async {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    final key = await pbkdf2.deriveKeyFromPassword(
      password: secret,
      nonce: salt,
    );
    return key.extractBytes();
  }

  Future<String> _computeVerifier(List<int> kekBytes, List<int> salt) async {
    final sha = Sha256();
    final digest = await sha.hash([...kekBytes, ...salt, ...utf8.encode('grove-v1')]);
    return base64Encode(digest.bytes);
  }

  /// Creates a brand new [PinRecord] and returns the unlocked 32-byte DEK.
  Future<({PinRecord record, List<int> dek})> setupPin(String pin) async {
    final salt = _randomBytes(16);
    final dek = _randomBytes(32);
    final kekBytes = await _deriveKeyBytes(
      secret: pin,
      salt: salt,
      iterations: pbkdf2Iterations,
    );
    final verifier = await _computeVerifier(kekBytes, salt);
    final wrappedDek = await encryptBytes(dek, kekBytes);

    return (
      record: PinRecord(
        saltB64: base64Encode(salt),
        verifierB64: verifier,
        wrappedDekB64: wrappedDek,
        iterations: pbkdf2Iterations,
      ),
      dek: dek,
    );
  }

  /// Verifies [pin] against [record]. Returns unlocked DEK on match, else null.
  Future<List<int>?> verifyPin(String pin, PinRecord record) async {
    final salt = base64Decode(record.saltB64);
    final kekBytes = await _deriveKeyBytes(
      secret: pin,
      salt: salt,
      iterations: record.iterations,
    );
    final candidate = await _computeVerifier(kekBytes, salt);
    if (!_constantTimeEquals(candidate, record.verifierB64)) {
      return null;
    }
    try {
      return await decryptBytes(record.wrappedDekB64, kekBytes);
    } catch (_) {
      return null;
    }
  }

  /// Re-wraps the existing DEK under [newPin]. Returns null if [oldPin] is wrong.
  Future<PinRecord?> changePin({
    required String oldPin,
    required String newPin,
    required PinRecord currentRecord,
  }) async {
    final dek = await verifyPin(oldPin, currentRecord);
    if (dek == null) return null;

    final newSalt = _randomBytes(16);
    final newKek = await _deriveKeyBytes(
      secret: newPin,
      salt: newSalt,
      iterations: pbkdf2Iterations,
    );
    final newVerifier = await _computeVerifier(newKek, newSalt);
    final newWrappedDek = await encryptBytes(dek, newKek);

    return PinRecord(
      saltB64: base64Encode(newSalt),
      verifierB64: newVerifier,
      wrappedDekB64: newWrappedDek,
      iterations: pbkdf2Iterations,
    );
  }

  /// Encrypts raw bytes with AES-256-GCM. Output format: base64(nonce|mac|cipher).
  Future<String> encryptBytes(List<int> plaintext, List<int> keyBytes) async {
    final nonce = _randomBytes(12);
    final box = await _aesGcm.encrypt(
      plaintext,
      secretKey: SecretKey(keyBytes),
      nonce: nonce,
    );
    return base64Encode([...box.nonce, ...box.mac.bytes, ...box.cipherText]);
  }

  /// Decrypts base64(nonce|mac|cipher) with AES-256-GCM.
  Future<List<int>> decryptBytes(String payloadB64, List<int> keyBytes) async {
    final combined = base64Decode(payloadB64);
    if (combined.length < 28) {
      throw const FormatException('Invalid encrypted payload');
    }
    final nonce = combined.sublist(0, 12);
    final macBytes = combined.sublist(12, 28);
    final cipherText = combined.sublist(28);
    final box = SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes));
    return _aesGcm.decrypt(box, secretKey: SecretKey(keyBytes));
  }

  /// Encrypts a UTF-8 string payload (used for locked & hidden notes).
  Future<String> encryptString(String plaintext, List<int> keyBytes) {
    return encryptBytes(utf8.encode(plaintext), keyBytes);
  }

  /// Decrypts a UTF-8 string payload.
  Future<String> decryptString(String payloadB64, List<int> keyBytes) async {
    final bytes = await decryptBytes(payloadB64, keyBytes);
    return utf8.decode(bytes);
  }

  /// Encrypts an entire backup JSON map with a user-supplied passphrase.
  Future<String> encryptBackup(
    Map<String, dynamic> data,
    String passphrase,
  ) async {
    final salt = _randomBytes(16);
    final key = await _deriveKeyBytes(
      secret: passphrase,
      salt: salt,
      iterations: pbkdf2Iterations,
    );
    final payload = await encryptString(jsonEncode(data), key);
    return jsonEncode({
      'format': 'grove-encrypted-backup',
      'version': 1,
      'iterations': pbkdf2Iterations,
      'salt': base64Encode(salt),
      'payload': payload,
    });
  }

  /// Decrypts a `.grove` encrypted backup archive using [passphrase].
  Future<Map<String, dynamic>> decryptBackup(
    String rawArchive,
    String passphrase,
  ) async {
    final envelope = jsonDecode(rawArchive) as Map<String, dynamic>;
    if (envelope['format'] != 'grove-encrypted-backup') {
      throw const FormatException('Not a valid QuellGram backup file.');
    }
    final salt = base64Decode(envelope['salt'] as String);
    final iterations = (envelope['iterations'] as num?)?.toInt() ?? 60000;
    final payload = envelope['payload'] as String;
    final key = await _deriveKeyBytes(
      secret: passphrase,
      salt: salt,
      iterations: iterations,
    );
    final plain = await decryptString(payload, key);
    return jsonDecode(plain) as Map<String, dynamic>;
  }

  bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    int diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
