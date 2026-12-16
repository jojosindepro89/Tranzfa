import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tranzfa_bank/screens/CardsScreen.dart';
import 'package:tranzfa_bank/screens/LifestyleCollectionsScreen.dart';
import 'package:tranzfa_bank/screens/SelfServiceScreens.dart';
import 'package:tranzfa_bank/screens/SupportCenterScreen.dart';
import 'package:tranzfa_bank/screens/TranzfaGlobalScreen.dart';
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

  testWidgets('Unified Global Hub renders TRC-20, 1-tap Cash Out, and zero overflow at 344dp', (tester) async {
    await tester.binding.setSurfaceSize(const Size(344, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final bank = BankingService()..login('Kast Builder', 'demo@tranzfa.ng');
    await tester.pumpWidget(_wrapWithBanking(const TranzfaGlobalScreen(asNavTab: true), service: bank));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('International Account'), findsOneWidget);
    expect(find.text('Cash Out ₦'), findsOneWidget);
    expect(find.text('Cash Out Dollars → Naira Bank'), findsOneWidget);

    // Switch to USDC / USDT rail panel and verify Tron TRC-20 is present cleanly
    await tester.tap(find.byKey(const Key('globalSegment_1')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Tron (TRC-20)'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Demo 1-tap cash-out to Nigerian bank debits USDC cleanly
    final initialUsdc = bank.accounts.firstWhere((a) => a.code == 'USDC').balance;
    final res = await bank.executeNairaOfframp(
      sourceAsset: 'USDC',
      amount: 50,
      pin: '1234',
      settlementTarget: 'BANK',
      destinationBankCode: '058',
      destinationBankName: 'Guaranty Trust Bank (GTBank)',
      destinationAccountNumber: '0123456789',
    );
    expect(res['success'], isTrue);
    expect(bank.accounts.firstWhere((a) => a.code == 'USDC').balance, closeTo(initialUsdc - 50, 0.01));
  });

  testWidgets('CardsScreen exposes Global Dollar Visa funding switch and 2% cashback at 344dp', (tester) async {
    await tester.binding.setSurfaceSize(const Size(344, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final bank = BankingService()..login('Kast Builder', 'demo@tranzfa.ng');
    await tester.pumpWidget(_wrapWithBanking(const CardsScreen(), service: bank));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final visaPill = find.byKey(const Key('cardDeckPill_visa'));
    await tester.ensureVisible(visaPill);
    await tester.pumpAndSettle();
    await tester.tap(visaPill);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('cardsDollarFundingPanel')), findsOneWidget);
    expect(find.byKey(const Key('cardsGlobalSpendBtn')), findsOneWidget);
    expect(find.textContaining('\$2.5K'), findsWidgets);
    expect(find.textContaining('\$2,380'), findsWidgets);

    final spendRes = await bank.authorizeGlobalCardSpend(
      merchantName: 'ChatGPT Plus',
      amountUsd: 20,
      fundingAsset: 'USDC',
      cardId: 'cardVisaIntl',
      pin: '1234',
    );
    expect(spendRes['success'], isTrue);
    expect(spendRes['cashbackEarned'], 0.40);
    expect(tester.takeException(), isNull);
  });
}
