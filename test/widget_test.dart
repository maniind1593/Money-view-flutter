import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_view_flutter/main.dart';
import 'package:money_view_flutter/app_security.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestSecurity extends AppSecurity {
  _TestSecurity() {
    hasPin = true;
  }

  @override
  Future<Duration> pinLockoutRemaining() async => Duration.zero;

  @override
  Future<bool> verifyPin(String pin) async => pin == '1234';

  @override
  Future<void> clearPinFailures() async {}

  @override
  Future<Duration> recordFailedPinAttempt() async => Duration.zero;
}

Future<void> _tapTile(WidgetTester tester, String label) async {
  final labelFinder = find.text(label);
  await tester.scrollUntilVisible(
    labelFinder,
    240,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  final tile = find.ancestor(
    of: labelFinder,
    matching: find.byType(ListTile),
  );
  expect(tile, findsOneWidget);
  await tester.tap(tile);
  await tester.pumpAndSettle();
}

Future<MoneyStore> _launchUnlocked(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final store = MoneyStore(await SharedPreferences.getInstance());
  await store.saveProfile('Test User', 'Tester');
  await tester.pumpWidget(
    MoneyViewApp(store: store, security: _TestSecurity()),
  );
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).first, '1234');
  await tester.tap(find.text('Unlock'));
  await tester.pumpAndSettle();
  expect(find.text('Total Balance'), findsOneWidget);
  return store;
}

void main() {
  testWidgets('first launch asks for a name and nickname', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MoneyStore(await SharedPreferences.getInstance());
    await tester.pumpWidget(
      MoneyViewApp(store: store, security: _TestSecurity()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Your name'), findsOneWidget);
    expect(find.text('Choose a nickname'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'Mani User');
    await tester.enterText(find.byType(TextField).at(1), 'Mani');
    await tester.tap(find.text('Save and continue'));
    await tester.pumpAndSettle();

    expect(store.userName, 'Mani User');
    expect(store.nickname, 'Mani');
    // The test security stub already has a PIN, so the app correctly shows
    // the locked state after profile setup rather than the first-run PIN setup.
    expect(find.text('Pocket Tracker is locked'), findsOneWidget);
  });

  testWidgets('home and More expose the expected navigation shortcuts',
      (tester) async {
    final store = await _launchUnlocked(tester);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Transactions'), findsOneWidget);
    expect(find.text('Budget'), findsOneWidget);
    expect(find.text('Reports'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);

    await tester.tap(find.text('More').last);
    await tester.pumpAndSettle();
    expect(find.text('Goals'), findsOneWidget);
    expect(find.text('Calculators'), findsOneWidget);
    expect(find.text('Currency Exchange'), findsOneWidget);
    expect(find.text('Gold Rates'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Debt Tracker'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    final debtTile = find.ancestor(
      of: find.text('Debt Tracker'),
      matching: find.byType(ListTile),
    );
    expect(debtTile, findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Backup & Restore'), findsOneWidget);
    expect(find.text('App Lock'), findsOneWidget);
    expect(find.text('Reminder'), findsOneWidget);
    expect(store.nickname, 'Tester');
  });

  testWidgets('reminder page offers a date and time for each bill',
      (tester) async {
    await _launchUnlocked(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await _tapTile(tester, 'Reminder');

    expect(find.text('Recurring Bill Reminders'), findsOneWidget);
    expect(
      find.text(
        'Monthly bill notifications use the date and time selected for each bill.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Add bill reminder'));
    await tester.pumpAndSettle();
    expect(find.text('First due date'), findsOneWidget);
    expect(find.text('Reminder time'), findsOneWidget);
  });

  testWidgets('currency exchange and gold rate pages are reachable',
      (tester) async {
    await _launchUnlocked(tester);
    await tester.tap(find.text('More').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Currency Exchange'));
    await tester.pumpAndSettle();
    expect(find.text('Check live rate'), findsOneWidget);

    await tester.tap(find.byTooltip('Back to menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gold Rates'));
    await tester.pumpAndSettle();
    expect(find.text('Live Gold Rates'), findsOneWidget);
    expect(find.textContaining('SAR for Saudi Arabia'), findsOneWidget);
  });

  test('debt records persist and round-trip through backup', () async {
    SharedPreferences.setMockInitialValues({});
    final store = MoneyStore(await SharedPreferences.getInstance());
    final debt = DebtRecord(
      id: 'debt-1',
      person: 'Ravi',
      amount: 1250,
      owedToMe: false,
      dueDate: '2027-01-15',
      settled: false,
      note: 'Shared travel cost',
    );

    await store.addDebt(debt);
    expect(store.debts, hasLength(1));
    final reloaded = MoneyStore(await SharedPreferences.getInstance());
    expect(reloaded.debts.single.amount, 1250);

    await reloaded.importBackup(store.exportBackup());
    expect(reloaded.debts.single.dueDate, '2027-01-15');
    expect(reloaded.debts.single.note, 'Shared travel cost');
    await reloaded.updateDebt(DebtRecord(
      id: 'debt-1',
      person: 'Ravi',
      amount: 1250,
      owedToMe: false,
      dueDate: '2027-01-15',
      settled: true,
      note: 'Shared travel cost',
    ));
    expect(reloaded.debts.single.settled, isTrue);
    await reloaded.deleteDebt('debt-1');
    expect(reloaded.debts, isEmpty);
  });

  testWidgets('Debt Tracker is available from More', (tester) async {
    final store = await _launchUnlocked(tester);
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await _tapTile(tester, 'Debt Tracker');

    expect(find.text('Debt overview'), findsOneWidget);
    expect(find.text('Add debt record'), findsOneWidget);
    expect(store.debts, isEmpty);
  });
}
