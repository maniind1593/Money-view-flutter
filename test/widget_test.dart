import 'package:flutter_test/flutter_test.dart';
import 'package:money_view_flutter/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('shows the native expense tracker navigation', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();

    await tester.pumpWidget(MoneyViewApp(store: MoneyStore(preferences)));
    await tester.pumpAndSettle();

    expect(find.text('Pocket Money'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Month'), findsOneWidget);
    expect(find.text('Plan'), findsOneWidget);
    expect(find.text('SAR / INR'), findsOneWidget);
  });
}
