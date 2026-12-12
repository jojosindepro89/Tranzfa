import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tranzfa_bank/screens/DashboardScreen.dart';
import 'package:tranzfa_bank/screens/LoginScreen.dart';
import 'package:tranzfa_bank/services/BankingService.dart';

Widget _wrapWithApp(Widget child) {
  return ChangeNotifierProvider(
    create: (_) => BankingService(),
    child: MaterialApp(home: child),
  );
}

void main() {
  testWidgets('Demo login button signs in and opens DashboardScreen', (tester) async {
    await tester.pumpWidget(_wrapWithApp(const LoginScreen()));

    final demoButton = find.text('Demo Login (demo@tranzfa.test)');
    expect(demoButton, findsOneWidget);

    await tester.ensureVisible(demoButton);
    await tester.tap(demoButton);
    await tester.pumpAndSettle();

    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(find.textContaining('Demo'), findsWidgets);
  });

  testWidgets('Demo email and password sign in opens DashboardScreen', (tester) async {
    await tester.pumpWidget(_wrapWithApp(const LoginScreen()));

    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(2));

    await tester.enterText(fields.at(0), 'demo@tranzfa.test');
    await tester.enterText(fields.at(1), 'DemoPass123!');

    final loginButton = find.widgetWithText(ElevatedButton, 'Log In');
    await tester.ensureVisible(loginButton);
    await tester.tap(loginButton);
    await tester.pumpAndSettle();

    expect(find.byType(DashboardScreen), findsOneWidget);
  });

  testWidgets('Dismissing PIN modal disposes controller after route closes cleanly', (tester) async {
    await tester.pumpWidget(_wrapWithApp(const LoginScreen()));

    final pinTrigger = find.text('SIGN IN WITH PIN');
    await tester.ensureVisible(pinTrigger);
    await tester.tap(pinTrigger);
    await tester.pumpAndSettle();

    // Dismiss the bottom sheet by tapping the barrier above it.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('Demo PIN 1234 signs in and opens DashboardScreen', (tester) async {
    await tester.pumpWidget(_wrapWithApp(const LoginScreen()));

    final pinTrigger = find.text('SIGN IN WITH PIN');
    await tester.ensureVisible(pinTrigger);
    await tester.tap(pinTrigger);
    await tester.pumpAndSettle();

    final sheetFields = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(TextField),
    );
    await tester.enterText(sheetFields.first, '1234');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in with PIN'));
    await tester.pumpAndSettle();

    expect(find.byType(DashboardScreen), findsOneWidget);
  });
}
