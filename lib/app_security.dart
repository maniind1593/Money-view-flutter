import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Stores the PIN verifier and biometric preference in Android secure storage.
/// The PIN itself is never persisted.
class AppSecurity {
  AppSecurity({FlutterSecureStorage? storage, LocalAuthentication? localAuth})
      : _storage = storage ?? const FlutterSecureStorage(
          aOptions: AndroidOptions(encryptedSharedPreferences: true),
        ),
        _localAuth = localAuth ?? LocalAuthentication();

  static const _hashKey = 'app_lock_pin_hash_v1';
  static const _saltKey = 'app_lock_pin_salt_v1';
  static const _biometricKey = 'app_lock_biometric_enabled_v1';
  static const _iterations = 120000;
  final FlutterSecureStorage _storage;
  final LocalAuthentication _localAuth;
  final _pbkdf2 = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: _iterations, bits: 256);
  bool hasPin = false;
  bool biometricEnabled = false;

  Future<void> initialize() async {
    final values = await Future.wait([
      _storage.read(key: _hashKey), _storage.read(key: _saltKey), _storage.read(key: _biometricKey),
    ]);
    hasPin = values[0] != null && values[1] != null;
    biometricEnabled = hasPin && values[2] == 'true';
  }

  Future<void> configurePin(String pin) async {
    if (!RegExp(r'^\d{4,8}
    final random = Random.secure();
    final salt = List<int>.generate(16, (_) => random.nextInt(256));
    final key = await _pbkdf2.deriveKey(secretKey: SecretKey(utf8.encode(pin)), nonce: salt);
    await _storage.write(key: _saltKey, value: base64UrlEncode(salt));
    await _storage.write(key: _hashKey, value: base64UrlEncode(await key.extractBytes()));
    hasPin = true;
  }

  Future<bool> verifyPin(String pin) async {
    if (!hasPin || !RegExp(r'^\d{4,8}
    final saltText = await _storage.read(key: _saltKey);
    final hashText = await _storage.read(key: _hashKey);
    if (saltText == null || hashText == null) {
      return false;
    }
    try {
      final salt = base64Url.decode(saltText), expected = base64Url.decode(hashText);
      final key = await _pbkdf2.deriveKey(secretKey: SecretKey(utf8.encode(pin)), nonce: salt);
      final actual = await key.extractBytes();
      if (actual.length != expected.length) {
        return false;
      }
      var diff = 0;
      for (var i = 0; i < actual.length; i++) { diff |= actual[i] ^ expected[i]; }
      return diff == 0;
    } on FormatException { return false; }
  }

  Future<bool> canUseBiometrics() async {
    try { return await _localAuth.isDeviceSupported() && await _localAuth.canCheckBiometrics; }
    on PlatformException { return false; }
  }

  Future<bool> authenticateBiometric() async {
    if (!hasPin || !biometricEnabled) {
      return false;
    }
    try {
      return await _localAuth.authenticate(
        localizedReason: 'Unlock your private finance data',
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
    } on PlatformException { return false; }
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    if (enabled && !hasPin) {
      throw StateError('Set an app PIN before enabling biometrics.');
    }
    if (enabled) {
      if (!await canUseBiometrics()) {
        throw StateError('Biometrics are not available on this device.');
      }
      final ok = await _localAuth.authenticate(
        localizedReason: 'Confirm biometric unlock for Pocket Money',
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
      if (!ok) {
        throw StateError('Biometric verification was not accepted.');
      }
    }
    await _storage.write(key: _biometricKey, value: enabled ? 'true' : 'false');
    biometricEnabled = enabled;
  }

  Future<void> disablePin() async {
    await _storage.delete(key: _hashKey);
    await _storage.delete(key: _saltKey);
    await _storage.delete(key: _biometricKey);
    hasPin = false;
    biometricEnabled = false;
  }
}
).hasMatch(pin)) {
      throw const FormatException('PIN must contain 4 to 8 digits.');
    }
    final random = Random.secure();
    final salt = List<int>.generate(16, (_) => random.nextInt(256));
    final key = await _pbkdf2.deriveKey(secretKey: SecretKey(utf8.encode(pin)), nonce: salt);
    await _storage.write(key: _saltKey, value: base64UrlEncode(salt));
    await _storage.write(key: _hashKey, value: base64UrlEncode(await key.extractBytes()));
    hasPin = true;
  }

  Future<bool> verifyPin(String pin) async {
    if (!hasPin || !RegExp(r'^\d{4,8}$').hasMatch(pin)) return false;
    final saltText = await _storage.read(key: _saltKey);
    final hashText = await _storage.read(key: _hashKey);
    if (saltText == null || hashText == null) return false;
    try {
      final salt = base64Url.decode(saltText), expected = base64Url.decode(hashText);
      final key = await _pbkdf2.deriveKey(secretKey: SecretKey(utf8.encode(pin)), nonce: salt);
      final actual = await key.extractBytes();
      if (actual.length != expected.length) return false;
      var diff = 0;
      for (var i = 0; i < actual.length; i++) { diff |= actual[i] ^ expected[i]; }
      return diff == 0;
    } on FormatException { return false; }
  }

  Future<bool> canUseBiometrics() async {
    try { return await _localAuth.isDeviceSupported() && await _localAuth.canCheckBiometrics; }
    on PlatformException { return false; }
  }

  Future<bool> authenticateBiometric() async {
    if (!hasPin || !biometricEnabled) return false;
    try {
      return await _localAuth.authenticate(
        localizedReason: 'Unlock your private finance data',
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
    } on PlatformException { return false; }
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    if (enabled && !hasPin) throw StateError('Set an app PIN before enabling biometrics.');
    if (enabled) {
      if (!await canUseBiometrics()) throw StateError('Biometrics are not available on this device.');
      final ok = await _localAuth.authenticate(
        localizedReason: 'Confirm biometric unlock for Pocket Money',
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
      if (!ok) throw StateError('Biometric verification was not accepted.');
    }
    await _storage.write(key: _biometricKey, value: enabled ? 'true' : 'false');
    biometricEnabled = enabled;
  }

  Future<void> disablePin() async {
    await _storage.delete(key: _hashKey);
    await _storage.delete(key: _saltKey);
    await _storage.delete(key: _biometricKey);
    hasPin = false;
    biometricEnabled = false;
  }
}
).hasMatch(pin)) {
      return false;
    }
    final saltText = await _storage.read(key: _saltKey);
    final hashText = await _storage.read(key: _hashKey);
    if (saltText == null || hashText == null) return false;
    try {
      final salt = base64Url.decode(saltText), expected = base64Url.decode(hashText);
      final key = await _pbkdf2.deriveKey(secretKey: SecretKey(utf8.encode(pin)), nonce: salt);
      final actual = await key.extractBytes();
      if (actual.length != expected.length) return false;
      var diff = 0;
      for (var i = 0; i < actual.length; i++) { diff |= actual[i] ^ expected[i]; }
      return diff == 0;
    } on FormatException { return false; }
  }

  Future<bool> canUseBiometrics() async {
    try { return await _localAuth.isDeviceSupported() && await _localAuth.canCheckBiometrics; }
    on PlatformException { return false; }
  }

  Future<bool> authenticateBiometric() async {
    if (!hasPin || !biometricEnabled) return false;
    try {
      return await _localAuth.authenticate(
        localizedReason: 'Unlock your private finance data',
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
    } on PlatformException { return false; }
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    if (enabled && !hasPin) throw StateError('Set an app PIN before enabling biometrics.');
    if (enabled) {
      if (!await canUseBiometrics()) throw StateError('Biometrics are not available on this device.');
      final ok = await _localAuth.authenticate(
        localizedReason: 'Confirm biometric unlock for Pocket Money',
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
      if (!ok) throw StateError('Biometric verification was not accepted.');
    }
    await _storage.write(key: _biometricKey, value: enabled ? 'true' : 'false');
    biometricEnabled = enabled;
  }

  Future<void> disablePin() async {
    await _storage.delete(key: _hashKey);
    await _storage.delete(key: _saltKey);
    await _storage.delete(key: _biometricKey);
    hasPin = false;
    biometricEnabled = false;
  }
}
).hasMatch(pin)) {
      throw const FormatException('PIN must contain 4 to 8 digits.');
    }
    final random = Random.secure();
    final salt = List<int>.generate(16, (_) => random.nextInt(256));
    final key = await _pbkdf2.deriveKey(secretKey: SecretKey(utf8.encode(pin)), nonce: salt);
    await _storage.write(key: _saltKey, value: base64UrlEncode(salt));
    await _storage.write(key: _hashKey, value: base64UrlEncode(await key.extractBytes()));
    hasPin = true;
  }

  Future<bool> verifyPin(String pin) async {
    if (!hasPin || !RegExp(r'^\d{4,8}$').hasMatch(pin)) return false;
    final saltText = await _storage.read(key: _saltKey);
    final hashText = await _storage.read(key: _hashKey);
    if (saltText == null || hashText == null) return false;
    try {
      final salt = base64Url.decode(saltText), expected = base64Url.decode(hashText);
      final key = await _pbkdf2.deriveKey(secretKey: SecretKey(utf8.encode(pin)), nonce: salt);
      final actual = await key.extractBytes();
      if (actual.length != expected.length) return false;
      var diff = 0;
      for (var i = 0; i < actual.length; i++) { diff |= actual[i] ^ expected[i]; }
      return diff == 0;
    } on FormatException { return false; }
  }

  Future<bool> canUseBiometrics() async {
    try { return await _localAuth.isDeviceSupported() && await _localAuth.canCheckBiometrics; }
    on PlatformException { return false; }
  }

  Future<bool> authenticateBiometric() async {
    if (!hasPin || !biometricEnabled) return false;
    try {
      return await _localAuth.authenticate(
        localizedReason: 'Unlock your private finance data',
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
    } on PlatformException { return false; }
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    if (enabled && !hasPin) throw StateError('Set an app PIN before enabling biometrics.');
    if (enabled) {
      if (!await canUseBiometrics()) throw StateError('Biometrics are not available on this device.');
      final ok = await _localAuth.authenticate(
        localizedReason: 'Confirm biometric unlock for Pocket Money',
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
      if (!ok) throw StateError('Biometric verification was not accepted.');
    }
    await _storage.write(key: _biometricKey, value: enabled ? 'true' : 'false');
    biometricEnabled = enabled;
  }

  Future<void> disablePin() async {
    await _storage.delete(key: _hashKey);
    await _storage.delete(key: _saltKey);
    await _storage.delete(key: _biometricKey);
    hasPin = false;
    biometricEnabled = false;
  }
}
