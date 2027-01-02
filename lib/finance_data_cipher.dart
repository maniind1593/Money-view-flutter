import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Encrypts the complete finance database before it is written to preferences.
/// The 256-bit data key is kept separately in Android Keystore-backed storage.
class FinanceDataCipher {
  FinanceDataCipher._(this._key, {FlutterSecureStorage? secureStorage})
      : _secureStorage = secureStorage;

  static const _keyName = 'finance_data_key_v1';
  static const _encryptedDataKey = 'money_view_data_encrypted_v1';
  static const _legacyDataKey = 'money_view_data';
  static const _formatVersion = 1;

  final SecretKey _key;
  final FlutterSecureStorage? _secureStorage;
  final AesGcm _algorithm = AesGcm.with256bits();

  /// Loads the existing key or creates one in Android encrypted storage.
  static Future<FinanceDataCipher> create({
    FlutterSecureStorage? secureStorage,
  }) async {
    final storage = secureStorage ??
        const FlutterSecureStorage(
          aOptions: AndroidOptions(encryptedSharedPreferences: true),
        );
    var encodedKey = await storage.read(key: _keyName);
    if (encodedKey == null) {
      final bytes = List<int>.generate(32, (_) => Random.secure().nextInt(256));
      encodedKey = base64UrlEncode(bytes);
      await storage.write(key: _keyName, value: encodedKey);
    }

    final keyBytes = base64Url.decode(encodedKey);
    if (keyBytes.length != 32) {
      throw StateError('Finance encryption key is invalid; data was not changed.');
    }
    return FinanceDataCipher._(SecretKey(keyBytes), secureStorage: storage);
  }

  /// Test-only constructor. Production code must use [create].
  FinanceDataCipher.forTesting(List<int> key)
      : this._(SecretKey(key));

  Future<String> encryptPayload(String plaintext) async {
    final nonce = List<int>.generate(12, (_) => Random.secure().nextInt(256));
    final box = await _algorithm.encrypt(
      utf8.encode(plaintext),
      secretKey: _key,
      nonce: nonce,
      aad: utf8.encode('pocket-tracker-finance-v1'),
    );
    return jsonEncode({
      'version': _formatVersion,
      'nonce': base64UrlEncode(box.nonce),
      'ciphertext': base64UrlEncode(box.cipherText),
      'mac': base64UrlEncode(box.mac.bytes),
    });
  }

  Future<String> decryptPayload(String envelope) async {
    final decoded = jsonDecode(envelope);
    if (decoded is! Map<String, dynamic> ||
        decoded['version'] != _formatVersion ||
        decoded['nonce'] is! String ||
        decoded['ciphertext'] is! String ||
        decoded['mac'] is! String) {
      throw const FormatException('Encrypted finance data format is invalid.');
    }

    final box = SecretBox(
      base64Url.decode(decoded['ciphertext'] as String),
      nonce: base64Url.decode(decoded['nonce'] as String),
      mac: Mac(base64Url.decode(decoded['mac'] as String)),
    );
    final clearBytes = await _algorithm.decrypt(
      box,
      secretKey: _key,
      aad: utf8.encode('pocket-tracker-finance-v1'),
    );
    return utf8.decode(clearBytes);
  }

  /// Reads encrypted data, or safely migrates the legacy plaintext value.
  /// The legacy value is removed only after the encrypted write succeeds.
  Future<String?> loadOrMigrate(SharedPreferences preferences) async {
    final encrypted = preferences.getString(_encryptedDataKey);
    if (encrypted != null) {
      return decryptPayload(encrypted);
    }

    final legacy = preferences.getString(_legacyDataKey);
    if (legacy == null) return null;

    final protectedValue = await encryptPayload(legacy);
    final saved = await preferences.setString(_encryptedDataKey, protectedValue);
    if (!saved) {
      throw StateError('Could not safely migrate finance data; original data was kept.');
    }
    await preferences.remove(_legacyDataKey);
    return legacy;
  }

  /// Stores encrypted finance data and removes legacy plaintext only after
  /// the encrypted value has been committed successfully.
  Future<void> save(SharedPreferences preferences, String plaintext) async {
    final protectedValue = await encryptPayload(plaintext);
    final saved = await preferences.setString(_encryptedDataKey, protectedValue);
    if (!saved) {
      throw StateError('Could not save encrypted finance data.');
    }
    await preferences.remove(_legacyDataKey);
  }
}
