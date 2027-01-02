import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_view_flutter/finance_data_cipher.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const payload = '{"entries":[{"id":"entry-1","amount":125.5}],"budget":900}';
  final key = List<int>.generate(32, (index) => index + 1);

  test('AES-GCM round-trips finance payloads', () async {
    final cipher = FinanceDataCipher.forTesting(key);
    final encrypted = await cipher.encryptPayload(payload);

    expect(encrypted, isNot(contains('"entries"')));
    expect(await cipher.decryptPayload(encrypted), payload);
  });

  test('uses a fresh nonce for each encryption', () async {
    final cipher = FinanceDataCipher.forTesting(key);
    final first = await cipher.encryptPayload(payload);
    final second = await cipher.encryptPayload(payload);

    expect(first, isNot(second));
    expect(await cipher.decryptPayload(first), payload);
    expect(await cipher.decryptPayload(second), payload);
  });

  test('rejects modified encrypted finance data', () async {
    final cipher = FinanceDataCipher.forTesting(key);
    final encrypted = await cipher.encryptPayload(payload);
    final decoded = Map<String, dynamic>.from(
      // The envelope is intentionally modified to prove authentication fails.
      (const JsonDecoder()).convert(encrypted) as Map,
    );
    final ciphertext = decoded['ciphertext'] as String;
    decoded['ciphertext'] = '${ciphertext.substring(0, ciphertext.length - 2)}AA';

    await expectLater(
      cipher.decryptPayload(const JsonEncoder().convert(decoded)),
      throwsA(anything),
    );
  });

  test('migrates legacy plaintext only after encrypted write succeeds', () async {
    SharedPreferences.setMockInitialValues({'money_view_data': payload});
    final preferences = await SharedPreferences.getInstance();
    final cipher = FinanceDataCipher.forTesting(key);

    expect(await cipher.loadOrMigrate(preferences), payload);
    expect(preferences.getString('money_view_data'), isNull);

    final encrypted = preferences.getString('money_view_data_encrypted_v1');
    expect(encrypted, isNotNull);
    expect(encrypted, isNot(contains('"entries"')));
    expect(await cipher.loadOrMigrate(preferences), payload);
  });
}
