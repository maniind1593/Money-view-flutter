import 'package:flutter_test/flutter_test.dart';
import 'package:money_view_flutter/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('shows the dashboard and screenshot-inspired navigation',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();

    await tester.pumpWidget(MoneyViewApp(store: MoneyStore(preferences)));
    await tester.pumpAndSettle();

    expect(find.text('Home Dashboard'), findsOneWidget);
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
    expect(find.text('Settings'), findsOneWidget);

    await tester.tap(find.text('Currency Exchange'));
    await tester.pumpAndSettle();
    expect(find.text('Check live rate'), findsOneWidget);
  });
}
