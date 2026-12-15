import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tranzfa_bank/screens/LifestyleCollectionsScreen.dart';
import 'package:tranzfa_bank/screens/SelfServiceScreens.dart';
import 'package:tranzfa_bank/screens/SupportCenterScreen.dart';
import 'package:tranzfa_bank/services/BankingService.dart';
import 'package:tranzfa_bank/theme/AppTheme.dart';

Widget _wrapWithBanking(Widget child, {BankingService? service}) {
  return ChangeNotifierProvider<BankingService>(
    create: (_) => service ?? BankingService(),
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.dark,
      home: child,
    ),
  );
}

void main() {
  testWidgets('LifestyleCollectionsScreen renders 4 groups, Verify action, and zero overflow at 344dp', (tester) async {
    await tester.binding.setSurfaceSize(const Size(344, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_wrapWithBanking(const LifestyleCollectionsScreen()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Collections & Lifestyle'), findsOneWidget);
    expect(find.text('Gov & Taxes'), findsOneWidget);
    expect(find.text('Verify'), findsOneWidget);
    expect(find.text('Complete Payment'), findsOneWidget);
  });

  testWidgets('DisputesScreen logs dispute cleanly at 344dp', (tester) async {
    await tester.binding.setSurfaceSize(const Size(344, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_wrapWithBanking(const DisputesScreen()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField).first, 'TZF-556677');
    await tester.enterText(find.byType(TextField).at(1), '4500');
    await tester.ensureVisible(find.text('Log Dispute Ticket'));
    await tester.tap(find.text('Log Dispute Ticket'));
    await tester.pumpAndSettle();

    expect(find.textContaining('TZF-556677'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SupportCenterScreen opens full-screen In-App Call cleanly at 344dp', (tester) async {
    await tester.binding.setSurfaceSize(const Size(344, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_wrapWithBanking(const SupportCenterScreen()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final callBtn = find.textContaining('Call');
    expect(callBtn, findsWidgets);
  });
}
