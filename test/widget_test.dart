import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_view_flutter/main.dart';
import 'package:money_view_flutter/app_security.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('first launch asks for a name and nickname', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final store = MoneyStore(preferences);

    await tester.pumpWidget(MoneyViewApp(store: store, security: AppSecurity()));
    await tester.pumpAndSettle();
    expect(find.text('Your name'), findsOneWidget);
    expect(find.text('Choose a nickname'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'Mani User');
    await tester.enterText(find.byType(TextField).at(1), 'Mani');
    await tester.tap(find.text('Save and continue'));
    await tester.pumpAndSettle();

    expect(store.userName, 'Mani User');
    expect(store.nickname, 'Mani');
    expect(find.textContaining('Mani'), findsOneWidget);
  });

  testWidgets('home opens settings and More contains the tool shortcuts',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();

    final store = MoneyStore(preferences);
    await store.saveProfile('Test User', 'Tester');
    await tester.pumpWidget(MoneyViewApp(store: store, security: AppSecurity()));
    await tester.pumpAndSettle();

    expect(find.textContaining('Tester'), findsOneWidget);
    expect(find.text('Total Balance'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Transactions'), findsOneWidget);
    expect(find.text('Budget'), findsOneWidget);
    expect(find.text('Reports'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);

    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.text('Goals'), findsOneWidget);
    expect(find.text('Calculators'), findsOneWidget);
    expect(find.text('Currency Exchange'), findsOneWidget);
    expect(find.text('Settings'), findsNothing);
    expect(find.text('Backup & Restore'), findsNothing);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Backup & Restore'), findsOneWidget);
    expect(find.text('App Lock'), findsOneWidget);
    expect(find.text('Reminder'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('Font Size'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('UI Themes'), findsOneWidget);
  });

  testWidgets('settings expose bill due dates, font size, and UI themes',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final store = MoneyStore(preferences);
    await store.saveProfile('Test User', 'Tester');

    await tester.pumpWidget(MoneyViewApp(store: store, security: AppSecurity()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reminder'));
    await tester.pumpAndSettle();
    expect(find.text('Recurring Bill Reminders'), findsOneWidget);
    expect(find.textContaining('Monthly bill notifications are scheduled'),
        findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Font Size'));
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.tap(find.text('UI Themes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calm Teal'));
    await tester.pumpAndSettle();
    expect(store.uiTheme, 'teal');
  });

  testWidgets('currency exchange offers the live rate check', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();

    final store = MoneyStore(preferences);
    await store.saveProfile('Test User', 'Tester');
    await tester.pumpWidget(MoneyViewApp(store: store, security: AppSecurity()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Currency Exchange'));
    await tester.pumpAndSettle();
    expect(find.text('Check live rate'), findsOneWidget);
  });
  test('debt records persist and round-trip through backup', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final store = MoneyStore(preferences);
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
    expect(store.debts.single.person, 'Ravi');

    final reloaded = MoneyStore(await SharedPreferences.getInstance());
    expect(reloaded.debts.single.amount, 1250);

    final backup = store.exportBackup();
    await reloaded.importBackup(backup);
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
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final store = MoneyStore(preferences);
    await store.saveProfile('Test User', 'Tester');

    await tester.pumpWidget(MoneyViewApp(
      store: store,
      security: AppSecurity(),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Debt Tracker'));
    await tester.pumpAndSettle();

    expect(find.text('Debt overview'), findsOneWidget);
    expect(find.text('Add debt record'), findsOneWidget);
    expect(store.debts, isEmpty);
  });

}
