import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Stores the PIN verifier and biometric preference in Android secure storage.
/// The PIN itself is never persisted.
class AppSecurity {
  AppSecurity({
    FlutterSecureStorage? storage,
    LocalAuthentication? localAuth,
  })  : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            ),
        _localAuth = localAuth ?? LocalAuthentication();

  static const _hashKey = 'app_lock_pin_hash_v1';
  static const _saltKey = 'app_lock_pin_salt_v1';
  static const _biometricKey = 'app_lock_biometric_enabled_v1';
  static const _failedAttemptsKey = 'app_lock_failed_attempts_v1';
  static const _lockoutUntilKey = 'app_lock_lockout_until_v1';
  static const _iterations = 120000;

  final FlutterSecureStorage _storage;
  final LocalAuthentication _localAuth;
  final _pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: _iterations,
    bits: 256,
  );

  bool hasPin = false;
  bool biometricEnabled = false;

  Future<void> initialize() async {
    final values = await Future.wait([
      _storage.read(key: _hashKey),
      _storage.read(key: _saltKey),
      _storage.read(key: _biometricKey),
    ]);
    hasPin = values[0] != null && values[1] != null;
    biometricEnabled = hasPin && values[2] == 'true';
  }

  Future<void> configurePin(String pin) async {
    if (!RegExp(r'^\d{4,8}$').hasMatch(pin)) {
      throw const FormatException('PIN must contain 4 to 8 digits.');
    }

    final random = Random.secure();
    final salt = List<int>.generate(16, (_) => random.nextInt(256));
    final key = await _pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(pin)),
      nonce: salt,
    );

    await _storage.write(key: _saltKey, value: base64UrlEncode(salt));
    await _storage.write(
      key: _hashKey,
      value: base64UrlEncode(await key.extractBytes()),
    );
    hasPin = true;
    await clearPinFailures();
  }

  /// Persists progressive PIN lockout so restarting the app cannot bypass it.
  Future<Duration> recordFailedPinAttempt() async {
    final previous = int.tryParse(
          await _storage.read(key: _failedAttemptsKey) ?? '0',
        ) ??
        0;
    final attempts = previous + 1;
    const delays = [15, 30, 60, 120, 240, 480, 960, 1920];
    final seconds = delays[(attempts - 1).clamp(0, delays.length - 1).toInt()];
    final until = DateTime.now().add(Duration(seconds: seconds));
    await _storage.write(key: _failedAttemptsKey, value: '$attempts');
    await _storage.write(
      key: _lockoutUntilKey,
      value: '${until.millisecondsSinceEpoch}',
    );
    return Duration(seconds: seconds);
  }

  Future<Duration> pinLockoutRemaining() async {
    final raw = await _storage.read(key: _lockoutUntilKey);
    final timestamp = int.tryParse(raw ?? '');
    if (timestamp == null) return Duration.zero;
    final remaining = DateTime.fromMillisecondsSinceEpoch(timestamp)
        .difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  Future<void> clearPinFailures() async {
    await _storage.delete(key: _failedAttemptsKey);
    await _storage.delete(key: _lockoutUntilKey);
  }

  Future<bool> verifyPin(String pin) async {
    if (!hasPin || !RegExp(r'^\d{4,8}$').hasMatch(pin)) {
      return false;
    }

    final saltText = await _storage.read(key: _saltKey);
    final hashText = await _storage.read(key: _hashKey);
    if (saltText == null || hashText == null) {
      return false;
    }

    try {
      final salt = base64Url.decode(saltText);
      final expected = base64Url.decode(hashText);
      final key = await _pbkdf2.deriveKey(
        secretKey: SecretKey(utf8.encode(pin)),
        nonce: salt,
      );
      final actual = await key.extractBytes();

      if (actual.length != expected.length) {
        return false;
      }

      var difference = 0;
      for (var i = 0; i < actual.length; i++) {
        difference |= actual[i] ^ expected[i];
      }
      return difference == 0;
    } on FormatException {
      return false;
    }
  }

  Future<bool> canUseBiometrics() async {
    try {
      return await _localAuth.isDeviceSupported() &&
          await _localAuth.canCheckBiometrics;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> authenticateBiometric() async {
    if (!hasPin || !biometricEnabled) {
      return false;
    }

    try {
      return await _localAuth.authenticate(
        localizedReason: 'Unlock your private finance data',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    if (enabled && !hasPin) {
      throw StateError('Set an app PIN before enabling biometrics.');
    }

    if (enabled) {
      if (!await canUseBiometrics()) {
        throw StateError('Biometrics are not available on this device.');
      }

      final accepted = await _localAuth.authenticate(
        localizedReason: 'Confirm biometric unlock for Pocket Tracker',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
      if (!accepted) {
        throw StateError('Biometric verification was not accepted.');
      }
    }

    await _storage.write(
      key: _biometricKey,
      value: enabled ? 'true' : 'false',
    );
    biometricEnabled = enabled;
  }

  Future<void> disablePin() async {
    await _storage.delete(key: _hashKey);
    await _storage.delete(key: _saltKey);
    await _storage.delete(key: _biometricKey);
    hasPin = false;
    biometricEnabled = false;
    await clearPinFailures();
  }
}
