import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_view_flutter/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'imports entries and settings from the previous web backup format',
    () async {
      final preferences = await SharedPreferences.getInstance();
      final store = MoneyStore(preferences);

      await store.importBackup(
        jsonEncode({
          'fx': 25.5,
          'bud': 12000,
          'e': [
            {
              'id': 42,
              'd': '2026-12-25',
              't': 'exp',
              'a': 255,
              'o': 10,
              'u': 'SAR',
              'c': 'food',
              'n': 'Dinner',
            },
            {
              'id': 43,
              'd': '2026-12-25',
              't': 'inc',
              'a': 5000,
              'o': 5000,
              'u': 'INR',
              'c': 'sal',
              'n': 'Pay',
            },
          ],
          'goals': [],
          'rec': [],
          'rm': [],
        }),
      );

      expect(store.rate, 25.5);
      expect(store.budget, 12000);
      expect(store.entries, hasLength(2));
      expect(store.entries.first.category, 'Food');
      expect(store.entries.first.currency, 'SAR');
      expect(store.entries.first.amount, 255);
      expect(store.entries.last.income, isTrue);
      expect(store.entries.last.category, 'Salary');
    },
  );

  test('rejects backup text without an entry list', () async {
    final preferences = await SharedPreferences.getInstance();
    final store = MoneyStore(preferences);

    await expectLater(
      store.importBackup('{"budget": 1000}'),
      throwsA(isA<FormatException>()),
    );
  });
}
