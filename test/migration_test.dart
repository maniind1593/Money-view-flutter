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
  test('malformed backup never partially replaces existing finance data', () async {
    final preferences = await SharedPreferences.getInstance();
    final store = MoneyStore(preferences);
    await store.saveEntry(
      LedgerEntry(
        id: 'keep-me',
        date: '2026-12-30',
        amount: 125,
        category: 'Food',
        note: 'Existing record',
        income: false,
        currency: 'SAR',
        originalAmount: 125,
      ),
    );

    await expectLater(
      store.importBackup(jsonEncode({
        'entries': [
          {
            'id': 'new-record',
            'date': '2026-12-29',
            'amount': 999,
            'category': 'Travel',
            'income': false,
          },
        ],
        'debts': [
          {
            'id': 'bad-debt',
            'person': 'Invalid',
            'amount': 'not-a-number',
            'owedToMe': false,
          },
        ],
      })),
      throwsA(anything),
    );

    expect(store.entries, hasLength(1));
    expect(store.entries.single.id, 'keep-me');
    expect(store.entries.single.note, 'Existing record');
  });

}
