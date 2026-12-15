import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:tranzfa_bank/models/BankingModels.dart';
import 'package:tranzfa_bank/screens/AiAssistantScreen.dart';
import 'package:tranzfa_bank/screens/BillsScreen.dart';
import 'package:tranzfa_bank/screens/CardlessWithdrawalScreen.dart';
import 'package:tranzfa_bank/screens/CardsScreen.dart';
import 'package:tranzfa_bank/screens/DashboardScreen.dart';
import 'package:tranzfa_bank/screens/ForgotPasswordScreen.dart';
import 'package:tranzfa_bank/screens/InvoiceGeneratorScreen.dart';
import 'package:tranzfa_bank/screens/LifestyleCollectionsScreen.dart';
import 'package:tranzfa_bank/screens/PersonalDetailsScreen.dart';
import 'package:tranzfa_bank/screens/ProfileScreen.dart';
import 'package:tranzfa_bank/screens/SendMoneyScreen.dart';
import 'package:tranzfa_bank/screens/SupportCenterScreen.dart';
import 'package:tranzfa_bank/screens/TransactionReceiptScreen.dart';
import 'package:tranzfa_bank/screens/TranzfaGlobalScreen.dart';
import 'package:tranzfa_bank/screens/TranzfaSavingsScreen.dart';
import 'package:tranzfa_bank/services/AiService.dart';
import 'package:tranzfa_bank/services/BankingService.dart';
import 'package:tranzfa_bank/services/InvoicePdfService.dart';
import 'package:tranzfa_bank/services/VtuService.dart';
import 'package:tranzfa_bank/theme/AppTheme.dart';
import 'package:tranzfa_bank/widgets/TranzfaCardStack.dart';
import 'package:tranzfa_bank/widgets/TranzfaQuickLinkLogos.dart';
import 'package:tranzfa_bank/widgets/TranzfaUi.dart';
import 'package:tranzfa_bank/widgets/VirtualCardWidget.dart';

Widget _wrapWithApp(
  Widget child, {
  BankingService? bankService,
  bool demoLogin = true,
}) {
  final service = bankService ?? BankingService();
  if (demoLogin && !service.isLoggedIn) {
    service.login('Adaobi Okafor', 'demo@tranzfa.ng');
  }
  return ChangeNotifierProvider<BankingService>.value(
    value: service,
    child: Consumer<BankingService>(
      builder: (_, s, __) => MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: s.themeMode,
        home: child,
      ),
    ),
  );
}

void main() {
  group('Tranzfa Pure Naira Banking Suite', () {
    testWidgets(
      'Dashboard renders pure Naira Light Mode, 4x2 Quick Links, zero FX/Ecosystems, and Recent activity',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final service = BankingService();
        expect(service.themePreference, AppThemePreference.light);
        expect(service.themeMode, ThemeMode.light);

        await tester.pumpWidget(
          _wrapWithApp(const DashboardScreen(), bankService: service),
        );
        await tester.pump(const Duration(milliseconds: 250));

        // Floating Tranzfa AI orb, plain copyable account number (no NGN Current or @demouser prefix) & collapsible Account Info
        expect(find.byKey(const Key('tranzfaFloatingAiBtn')), findsOneWidget);
        expect(find.byType(TranzfaMark), findsWidgets);
        expect(find.text('Account Info'), findsOneWidget);
        expect(find.byKey(const Key('dashboardCopyAccountBtn')), findsOneWidget);
        expect(find.text('2048591823'), findsOneWidget);
        expect(find.textContaining('@demouser'), findsNothing);
        expect(find.textContaining('NUBAN:'), findsNothing);
        expect(find.text('NGN Current'), findsNothing);

        await tester.tap(find.byKey(const Key('dashboardCopyAccountBtn')));
        await tester.pump();
        expect(find.text('Account number copied: 2048591823'), findsOneWidget);

        await tester.tap(find.byKey(const Key('dashboardAccountInfoToggle')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('dashboardAccountInfoDrawer')), findsOneWidget);
        expect(find.text('2048591823'), findsWidgets);
        expect(find.text('Account Details'), findsOneWidget);

        // Pure Naira triple actions (no FX Swap or foreign tabs)
        expect(find.text('Send'), findsOneWidget);
        expect(find.text('Add Money'), findsOneWidget);
        expect(find.text('Request'), findsOneWidget);
        expect(find.text('FX Swap'), findsNothing);
        expect(find.text('USD'), findsNothing);
        expect(find.text('USDC'), findsNothing);

        // Cardless homepage with 8 Quick Links (4 rows x 2 cards) & Recent activity directly after
        expect(find.byType(TranzfaMetalCard), findsNothing);
        expect(find.text('Manage'), findsNothing);
        expect(find.text('Cards'), findsNothing);

        expect(find.text('Quick Links'), findsOneWidget);
        expect(find.byType(TranzfaQuickLogoEmblem), findsNWidgets(8));
        expect(find.byKey(const Key('dashboardQuickLogoOtherBanks')), findsOneWidget);
        expect(find.byKey(const Key('dashboardQuickLogoBillPayments')), findsOneWidget);
        expect(find.byKey(const Key('dashboardQuickLogoCardServices')), findsOneWidget);
        expect(find.byKey(const Key('dashboardQuickLogoAirtime')), findsOneWidget);
        expect(find.byKey(const Key('dashboardQuickLogoSavings')), findsOneWidget);
        expect(find.byKey(const Key('dashboardQuickLogoCardless')), findsOneWidget);
        expect(find.byKey(const Key('dashboardQuickLogoGovTax')), findsOneWidget);
        expect(find.byKey(const Key('dashboardQuickLogoInvoice')), findsOneWidget);

        expect(find.text('Other Banks'), findsOneWidget);
        expect(find.text('Bill Payments'), findsOneWidget);
        expect(find.text('Card Services'), findsOneWidget);
        expect(find.text('Airtime & Data'), findsOneWidget);
        expect(find.text('Savings'), findsOneWidget);
        expect(find.text('Cardless'), findsOneWidget);
        expect(find.text('Gov & Tax'), findsOneWidget);
        expect(find.text('Create Invoice'), findsOneWidget);
        expect(find.text('Cable TV'), findsNothing);
        expect(find.text('Recent activity'), findsOneWidget);

        // Verify 4-tab navbar (Home, Transfer, Global, Menu) with Cards & Bills removed
        expect(find.byType(TranzfaSlimLogoIcon), findsOneWidget);
        expect(find.byType(TranzfaUniqueMenuIcon), findsOneWidget);
        expect(find.text('Home'), findsOneWidget);
        expect(find.text('Transfer'), findsOneWidget);
        expect(find.text('Global'), findsOneWidget);
        expect(find.text('Menu'), findsOneWidget);
        expect(find.text('Bills'), findsNothing);
        expect(find.text('Pay'), findsNothing);

        await tester.tap(find.byKey(const Key('dashboardProfileAvatar')));
        await tester.pumpAndSettle();
        expect(find.byType(PersonalDetailsScreen), findsOneWidget);
        expect(find.byKey(const Key('personalDetailsAvatar')), findsOneWidget);
        expect(find.text('Add Profile Picture'), findsOneWidget);
        Navigator.of(tester.element(find.byType(PersonalDetailsScreen))).pop();
        await tester.pumpAndSettle();

        // Removed Tranzfa Ecosystems / Currency Swap & forbidden strings
        expect(find.text('Tranzfa Ecosystems'), findsNothing);
        expect(find.text('Currency Swap'), findsNothing);
        expect(find.text('Tranzfa Global'), findsNothing);
        expect(find.text('Stablecoins'), findsNothing);
        expect(find.text('Tranzfa Grow'), findsNothing);
        expect(find.textContaining('Loan'), findsNothing);
        expect(find.textContaining('Yield'), findsNothing);
      },
    );

    testWidgets(
      'Dashboard Quick Links route to Other Banks, Bills, Card Services, Savings, Cardless, Gov & Tax, and Invoice',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(_wrapWithApp(const DashboardScreen()));
        await tester.pump(const Duration(milliseconds: 250));
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -240),
        );
        await tester.pump(const Duration(milliseconds: 250));

        await tester.tap(find.byKey(const Key('dashboardQuickLogoOtherBanks')));
        await tester.pumpAndSettle();
        final sendScreen = tester.widget<SendMoneyScreen>(find.byType(SendMoneyScreen));
        expect(sendScreen.initialTab, 2);
        Navigator.of(tester.element(find.byType(SendMoneyScreen))).pop();
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('dashboardQuickLogoBillPayments')));
        await tester.pumpAndSettle();
        final billsElectricity = tester.widget<BillsScreen>(find.byType(BillsScreen));
        expect(billsElectricity.initialCategory, VtuCategory.electricity);
        Navigator.of(tester.element(find.byType(BillsScreen))).pop();
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('dashboardQuickLogoCardServices')));
        await tester.pumpAndSettle();
        expect(find.byType(CardsScreen), findsOneWidget);
        Navigator.of(tester.element(find.byType(CardsScreen))).pop();
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('dashboardQuickLogoSavings')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('dashboardQuickLogoSavings')));
        await tester.pumpAndSettle();
        expect(find.byType(TranzfaSavingsScreen), findsOneWidget);
        Navigator.of(tester.element(find.byType(TranzfaSavingsScreen))).pop();
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('dashboardQuickLogoInvoice')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('dashboardQuickLogoInvoice')));
        await tester.pumpAndSettle();
        expect(find.byType(InvoiceGeneratorScreen), findsOneWidget);
        Navigator.of(tester.element(find.byType(InvoiceGeneratorScreen))).pop();
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('dashboardQuickLogoGovTax')));
        await tester.pumpAndSettle();
        expect(find.byType(LifestyleCollectionsScreen), findsOneWidget);
        Navigator.of(tester.element(find.byType(LifestyleCollectionsScreen))).pop();
        await tester.pumpAndSettle();

        await tester.tap(find.text('Global'));
        await tester.pumpAndSettle();
        expect(find.byType(TranzfaGlobalScreen), findsOneWidget);
        expect(find.text('International Account'), findsOneWidget);
        expect(find.text('Send Wire'), findsOneWidget);
      },
    );

    testWidgets(
      'SendMoneyScreen exposes Other Banks without NIBSS/NIP and embeds Beneficiaries',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(_wrapWithApp(const SendMoneyScreen(asNavTab: true)));
        await tester.pumpAndSettle();

        expect(find.text('Tranzfa to Tranzfa'), findsOneWidget);
        expect(find.text('Other Banks'), findsOneWidget);
        expect(find.text('Multiple Beneficiaries'), findsOneWidget);
        final routeIcons = tester
            .widgetList<TranzfaSvgIcon>(find.byType(TranzfaSvgIcon))
            .where((w) => const {'bank', 'send', 'grid'}.contains(w.name))
            .toList();
        expect(routeIcons, hasLength(3));
        expect(routeIcons.every((w) => w.color == AppTheme.tranzfaBlue), isTrue);
        expect(find.textContaining('NIBSS'), findsNothing);
        expect(find.textContaining('NIP'), findsNothing);

        expect(find.text('Own Account Transfer'), findsNothing);
        expect(find.text('Transfer to Phone Number'), findsNothing);
        expect(find.text('International Transfer'), findsNothing);

        await tester.tap(find.text('Other Banks'));
        await tester.pumpAndSettle();

        expect(find.text('New Transfer'), findsOneWidget);
        expect(find.text('Make Transfer to Beneficiary'), findsOneWidget);
        expect(find.text('Save as Beneficiary'), findsOneWidget);
        expect(find.textContaining('NIBSS'), findsNothing);
        expect(find.textContaining('NIP'), findsNothing);

        await tester.tap(
          find.byKey(const Key('otherBanksMakeBeneficiaryTransferBtn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Select Beneficiary to Pay'), findsOneWidget);
        expect(
          find.byKey(const Key('otherBanksBeneficiaryCard_0')),
          findsOneWidget,
        );

        // Verify Amount is clear (not prefilled 25,000), uses native phone keyboard, and custom keypad is removed
        final amountFieldFinder = find.byKey(const Key('transferAmountField'));
        expect(amountFieldFinder, findsOneWidget);
        final amountField = tester.widget<TextField>(amountFieldFinder);
        expect(amountField.controller?.text, isEmpty);
        expect(
          amountField.keyboardType,
          const TextInputType.numberWithOptions(decimal: true),
        );
        expect(find.byIcon(Icons.backspace_outlined), findsNothing);
        await tester.enterText(amountFieldFinder, '12500');
        await tester.pump();
        expect(amountField.controller?.text, '12500');
      },
    );

    testWidgets(
      'InvoiceGeneratorScreen is free to use, issues invoice, and collects instant Naira payment',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final service = BankingService()
          ..login('Adaobi Okafor', 'demo@tranzfa.ng');
        final startingBalance = service.ngnAccounts.first.balance;

        await tester.pumpWidget(
          _wrapWithApp(const InvoiceGeneratorScreen(), bankService: service),
        );
        await tester.pumpAndSettle();

        expect(find.text('FREE'), findsOneWidget);
        expect(find.text('Tranzfa AI Invoicing Pro'), findsNothing);
        expect(find.text('AI Smart Invoice Draft'), findsOneWidget);

        await tester.ensureVisible(
          find.widgetWithText(TextField, 'Customer Name'),
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Customer Name'),
          'Tunde Adeyemi',
        );
        await tester.ensureVisible(
          find.widgetWithText(TextField, 'Customer Phone or Email'),
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Customer Phone or Email'),
          '08035550192',
        );
        await tester.ensureVisible(
          find.widgetWithText(TextField, 'Add item description'),
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Add item description'),
          'Brand Strategy Workshop',
        );
        await tester.ensureVisible(
          find.widgetWithText(TextField, '₦ Price'),
        );
        await tester.enterText(
          find.widgetWithText(TextField, '₦ Price'),
          '35000',
        );
        await tester.ensureVisible(find.byTooltip('Add line item'));
        await tester.tap(find.byTooltip('Add line item'));
        await tester.pump();

        await tester.ensureVisible(find.text('Create Invoice & Payment Link'));
        await tester.tap(find.text('Create Invoice & Payment Link'));
        await tester.pumpAndSettle();

        expect(service.invoices.length, 1);
        expect(find.text('Receive Instant Pay'), findsOneWidget);

        await tester.ensureVisible(find.text('Receive Instant Pay'));
        await tester.tap(find.text('Receive Instant Pay'));
        await tester.pumpAndSettle();

        expect(find.byType(TransactionReceiptScreen), findsOneWidget);
        expect(service.ngnAccounts.first.balance, greaterThan(startingBalance));
      },
    );

    testWidgets('Floating AI opens AiAssistantScreen and answers prompt', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(_wrapWithApp(const DashboardScreen()));
      await tester.pump(const Duration(milliseconds: 250));

      await tester.tap(find.byKey(const Key('tranzfaFloatingAiBtn')));
      await tester.pumpAndSettle();

      expect(find.byType(AiAssistantScreen), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Summarize my balances');
      await tester.pump();
      await tester.tap(find.byKey(const Key('aiTextSendBtn')));
      await tester.pumpAndSettle();

      if (find.text('Choose what Tranzfa AI can use').evaluate().isNotEmpty) {
        await tester.tap(find.text('Chat only'));
        await tester.pumpAndSettle();
      }

      expect(find.text('Tranzfa AI'), findsWidgets);
    });

    testWidgets(
      'Tranzfa More screen displays account header, AI Invoice, and Account/Cards/Security/Help groups',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(_wrapWithApp(const ProfileScreen()));
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('More'), findsWidgets);
        expect(find.text('Account Number: 2048591823'), findsOneWidget);
        expect(find.text('Tranzfa AI Invoicing'), findsOneWidget);
        expect(find.text('Free'), findsOneWidget);
        expect(find.text('STATEMENTS & ACCOUNT'), findsOneWidget);
        expect(find.text('PAYMENTS & CARDS'), findsOneWidget);
        expect(find.text('SECURITY'), findsOneWidget);
        expect(find.text('GET HELP'), findsOneWidget);
        expect(find.text('Support System'), findsOneWidget);
        expect(find.text('Get Help & ATMs'), findsNothing);
        expect(find.textContaining('Branch Locator'), findsNothing);

        expect(find.text('TRANZFA ECOSYSTEMS'), findsNothing);
        expect(find.text('Tranzfa Private Vault'), findsNothing);
        expect(find.text('Tranzfa Global'), findsNothing);

        await tester.pumpWidget(_wrapWithApp(const TranzfaSavingsScreen()));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.textContaining('SafeLock'), findsWidgets);

        await tester.pumpWidget(_wrapWithApp(const CardlessWithdrawalScreen()));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.textContaining('Cardless'), findsWidgets);
      },
    );

    testWidgets('Cards display Option 1 TranzfaMark cleanly', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final service = BankingService()
        ..login('Adaobi Okafor', 'demo@tranzfa.ng');

      await tester.pumpWidget(
        _wrapWithApp(
          Scaffold(
            body: Column(
              children: [
                const TranzfaMetalCard(
                  holderName: 'ADAOBI OKAFOR',
                  last4: '4821',
                ),
                VirtualCardWidget(
                  card: service.cards.first,
                  onToggleFreeze: () {},
                ),
              ],
            ),
          ),
          bankService: service,
        ),
      );
      await tester.pump();
      expect(find.byType(TranzfaMark), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'CardsScreen removes bottom navbar and renders 1-2-3 Verve, Gold Mastercard, Visa stack with spend limits',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final service = BankingService()
          ..login('Adaobi Okafor', 'demo@tranzfa.ng');

        await tester.pumpWidget(
          _wrapWithApp(const CardsScreen(), bankService: service),
        );
        await tester.pumpAndSettle();

        expect(find.byType(TranzfaHomeNavBar), findsNothing);
        expect(find.byType(TranzfaCardStack), findsOneWidget);
        expect(find.byKey(const Key('cardDeckPill_verve')), findsOneWidget);
        expect(
          find.byKey(const Key('cardDeckPill_mastercard')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('cardDeckPill_visa')), findsOneWidget);

        expect(find.text('Spend Limits & Velocity'), findsOneWidget);
        expect(find.text('Daily Spend'), findsOneWidget);
        expect(find.text('Monthly Cap'), findsOneWidget);
        expect(find.text('ATM Withdrawal'), findsOneWidget);
        expect(find.text('Online & Web'), findsOneWidget);

        await tester.tap(find.byKey(const Key('cardDeckPill_mastercard')));
        await tester.pumpAndSettle();
        expect(find.text('MASTERCARD • Resets 12:00 AM daily'), findsOneWidget);
      },
    );

    testWidgets(
      'SupportCenterScreen removes physical branches, launches In-App Call Center, and generates AI support email queries',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final service = BankingService()
          ..login('Adaobi Okafor', 'demo@tranzfa.ng');

        await tester.pumpWidget(
          _wrapWithApp(const SupportCenterScreen(), bankService: service),
        );
        await tester.pumpAndSettle();

        expect(find.text('Support Center'), findsOneWidget);
        expect(find.text('+234 700 872 6932'), findsWidgets);
        expect(find.text('support@tranzfa.ng'), findsOneWidget);
        expect(find.textContaining('Victoria Island Flagship'), findsNothing);
        expect(find.text('BRANCHES & 24/7 ATMS'), findsNothing);

        // Open Full-Screen In-App Call Center from phone card
        await tester.tap(find.byKey(const Key('supportCallPhoneTile')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
        expect(find.text('Tranzfa In-App Call Center'), findsOneWidget);
        expect(find.text('Mute'), findsOneWidget);
        expect(find.text('Speaker'), findsOneWidget);
        expect(find.text('Keypad'), findsNothing);
        expect(find.text('NIP Transfers'), findsNothing);
        expect(find.text('Cards & Fraud'), findsNothing);
        expect(find.text('KYC & Limits'), findsNothing);
        expect(find.text('Switch Carrier'), findsOneWidget);

        // Close In-App Call Center
        final endBtn = find.text('End');
        await tester.ensureVisible(endBtn);
        await tester.tap(endBtn);
        await tester.pumpAndSettle();

        // Tap support email / quick query to generate AI queries & draft email
        final quickQuery = find.text('Pending NIP transfer reversal');
        await tester.ensureVisible(quickQuery);
        await tester.tap(quickQuery);
        await tester.pumpAndSettle();

        expect(find.text('AI Suggested Queries & Quick Help'), findsOneWidget);
        expect(
          find.text('How long do pending NIP reversals take?'),
          findsOneWidget,
        );

        final sendEmailBtn = find.text('Send Email to support@tranzfa.ng');
        await tester.ensureVisible(sendEmailBtn);
        await tester.tap(sendEmailBtn);
        await tester.pumpAndSettle();

        expect(service.disputeTickets, isNotEmpty);
        expect(service.disputeTickets.first.id, startsWith('SUP-'));
      },
    );

    testWidgets(
      'ForgotPasswordScreen executes Identify -> Verify -> Reset and updates demo password',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final service = BankingService();

        await tester.pumpWidget(
          _wrapWithApp(
            const ForgotPasswordScreen(),
            bankService: service,
            demoLogin: false,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('TRANZFA SECURITY VAULT'), findsOneWidget);
        expect(find.text('SMS OTP'), findsOneWidget);
        await tester.enterText(find.byType(TextField).first, 'demo@tranzfa.test');
        await tester.tap(find.text('Send Verification Code'));
        await tester.pumpAndSettle();

        expect(find.text('Enter 6-digit recovery vault code'), findsOneWidget);
        await tester.tap(find.text('Auto-fill Demo Code'));
        await tester.pump();
        await tester.tap(find.text('Verify Code'));
        await tester.pumpAndSettle();

        expect(find.text('Set your new password'), findsOneWidget);
        final pwFields = find.byType(TextField);
        await tester.enterText(pwFields.at(0), 'NewBankVault#2026');
        await tester.enterText(pwFields.at(1), 'NewBankVault#2026');
        await tester.pump();
        expect(find.text('Strength: Bank-Grade Vault'), findsOneWidget);

        await tester.ensureVisible(find.text('Update Password'));
        await tester.tap(find.text('Update Password'));
        await tester.pumpAndSettle();

        expect(find.text('Password Updated'), findsOneWidget);
        expect(service.verifyDemoPassword('NewBankVault#2026'), isTrue);
      },
    );

    test(
      'Tranzfa Savings SafeLock enforces target month lock, early-break fee deduction, and 0% penalty on maturity',
      () {
        final service = BankingService()
          ..login('Demo User', 'demo@tranzfa.ng');
        final startBalance = service.ngnAccounts.first.balance;
        final maturity = DateTime.now().add(const Duration(days: 180));

        final lockPlan = service.createSavingsPlan(
          title: 'Rent SafeLock Test',
          type: SavingsPlanType.safeLock,
          targetAmount: 100000,
          initialDeposit: 50000,
          maturityDate: maturity,
          isLocked: true,
          earlyBreakPenaltyPercent: 10.0,
        );

        expect(lockPlan, isNotNull);
        expect(lockPlan!.isLocked, isTrue);
        expect(service.ngnAccounts.first.balance, closeTo(startBalance - 50000, 0.01));

        // Early break before target maturity deducts 10% (₦5,000) and credits ₦45,000 net
        final earlyBreak = service.withdrawFromSavingsPlan(
          planId: lockPlan.id,
          amount: 50000,
          now: DateTime.now(),
        );
        expect(earlyBreak.success, isTrue);
        expect(earlyBreak.wasEarlyBreak, isTrue);
        expect(earlyBreak.penaltyPercent, closeTo(10.0, 0.01));
        expect(earlyBreak.penaltyAmount, closeTo(5000.0, 0.01));
        expect(earlyBreak.netCredited, closeTo(45000.0, 0.01));
        expect(service.ngnAccounts.first.balance, closeTo(startBalance - 5000.0, 0.01));

        // Full 0% penalty when withdrawn on or after maturity date
        final secondBalance = service.ngnAccounts.first.balance;
        final maturePlan = service.createSavingsPlan(
          title: 'Tuition SafeLock Test',
          type: SavingsPlanType.safeLock,
          targetAmount: 40000,
          initialDeposit: 20000,
          maturityDate: maturity,
          isLocked: true,
          earlyBreakPenaltyPercent: 10.0,
        );
        expect(maturePlan, isNotNull);

        final atMaturity = service.withdrawFromSavingsPlan(
          planId: maturePlan!.id,
          amount: 20000,
          now: maturity.add(const Duration(days: 1)),
        );
        expect(atMaturity.success, isTrue);
        expect(atMaturity.wasEarlyBreak, isFalse);
        expect(atMaturity.penaltyPercent, 0.0);
        expect(atMaturity.penaltyAmount, 0.0);
        expect(atMaturity.netCredited, closeTo(20000.0, 0.01));
        expect(service.ngnAccounts.first.balance, closeTo(secondBalance, 0.01));
      },
    );

    testWidgets(
      'TranzfaSavingsScreen creates locked target-month plan and deducts early break fee on withdrawal',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final service = BankingService()
          ..login('Demo User', 'demo@tranzfa.ng');
        final initialNgn = service.ngnAccounts.first.balance;

        await tester.pumpWidget(
          _wrapWithApp(
            const TranzfaSavingsScreen(),
            bankService: service,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Tranzfa Savings'), findsOneWidget);

        await tester.tap(find.byKey(const Key('savingsCreatePlanBtn')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('savingsTitleInput')),
          'Business Reserve',
        );
        await tester.enterText(
          find.byKey(const Key('savingsTargetInput')),
          '200000',
        );
        await tester.enterText(
          find.byKey(const Key('savingsDepositInput')),
          '40000',
        );
        await tester.ensureVisible(find.byKey(const Key('savingsConfirmCreateBtn')));
        await tester.tap(find.byKey(const Key('savingsConfirmCreateBtn')));
        await tester.pumpAndSettle();

        expect(find.text('Business Reserve'), findsOneWidget);
        expect(service.ngnAccounts.first.balance, closeTo(initialNgn - 40000, 0.01));

        final created = service.savingsPlans.firstWhere(
          (p) => p.title == 'Business Reserve',
        );

        await tester.ensureVisible(
          find.byKey(Key('savingsWithdraw_${created.id}')),
        );
        await tester.tap(find.byKey(Key('savingsWithdraw_${created.id}')));
        await tester.pumpAndSettle();

        expect(find.textContaining('Break SafeLock Early'), findsOneWidget);
        await tester.enterText(
          find.byKey(const Key('savingsWithdrawAmountInput')),
          '40000',
        );
        await tester.enterText(
          find.byKey(const Key('savingsWithdrawPinInput')),
          '1234',
        );
        await tester.ensureVisible(
          find.byKey(const Key('savingsConfirmWithdrawBtn')),
        );
        await tester.tap(find.byKey(const Key('savingsConfirmWithdrawBtn')));
        await tester.pumpAndSettle();

        expect(created.savedAmount, 0.0);
        // 6-month default duration carries a 10% early break fee (₦4,000), netting ₦36,000
        expect(service.ngnAccounts.first.balance, closeTo(initialNgn - 4000, 0.01));
      },
    );

    test(
      'InvoicePdfService builds valid %PDF-1.4 document both with and without embedded PNG logo',
      () async {
        final inv = TranzfaInvoice(
          id: 'invPdf1',
          invoiceNumber: 'TZF-INV-9012',
          customerName: 'Chidi Logistics',
          customerContact: 'chidi@logistics.ng',
          summary: 'Cloud Setup',
          items: const [
            InvoiceLineItem(description: 'Cloud Setup', quantity: 2, unitPrice: 30000),
          ],
          totalAmount: 60000,
          dueDateText: 'Due in 3 days',
          createdAt: DateTime(2026, 12, 15),
          paymentLink: 'https://pay.tranzfa.ng/inv/TZF-INV-9012',
          businessName: 'Zara Digital Studio',
          notes: 'Settle before Friday.',
        );

        final noLogoPdf = await InvoicePdfService.buildInvoicePdfBytes(
          invoice: inv,
          issuerName: 'Zara Digital Studio',
          accountNumber: '2048591823',
        );
        final noLogoText = latin1.decode(noLogoPdf, allowInvalid: true);
        expect(noLogoText, startsWith('%PDF-1.4'));
        expect(noLogoText, contains('Zara Digital Studio'));
        expect(noLogoText, contains('Chidi Logistics'));
        expect(noLogoText, contains('NGN 60,000.00'));
        expect(noLogoText, isNot(contains('/Subtype /Image')));
        expect(noLogoText, contains('%%EOF'));

        final png1x1 = base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
        );
        final withLogoPdf = await InvoicePdfService.buildInvoicePdfBytes(
          invoice: inv,
          issuerName: 'Zara Digital Studio',
          accountNumber: '2048591823',
          logoBytes: Uint8List.fromList(png1x1),
        );
        final withLogoText = latin1.decode(withLogoPdf, allowInvalid: true);
        expect(withLogoText, startsWith('%PDF-1.4'));
        expect(withLogoText, contains('/Subtype /Image'));
        expect(withLogoText, contains('/Filter /FlateDecode'));
        expect(withLogoText, contains('%%EOF'));
      },
    );

    testWidgets(
      'InvoiceGeneratorScreen uses OpenAI key for AI draft, supports optional logo upload, and exports PDF',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        addTearDown(() {
          AiService.resetDebugState();
          InvoicePdfService.debugSaveOverride = null;
          InvoicePdfService.debugShareOverride = null;
        });

        AiService.configureOpenAiForDebug(
          apiKey: 'sk-proj-test-key-0001',
          model: 'gpt-4.1-mini',
        );
        String? capturedAuth;
        AiService.httpClient = MockClient((request) async {
          capturedAuth = request.headers['Authorization'];
          return http.Response(
            jsonEncode({
              'output': [
                {
                  'content': [
                    {
                      'type': 'output_text',
                      'text': jsonEncode({
                        'title': 'Product Design Retainer',
                        'customerName': 'Bola Ventures',
                        'customerContact': 'accounts@bolaventures.ng',
                        'dueDays': 3,
                        'notes': 'Payable to Tranzfa NUBAN.',
                        'items': [
                          {
                            'description': 'UI Design System',
                            'quantity': 2,
                            'unitPrice': 45000,
                          },
                        ],
                      }),
                    },
                  ],
                },
              ],
            }),
            200,
          );
        });

        Uint8List? savedPdfBytes;
        Uint8List? sharedPdfBytes;
        InvoicePdfService.debugSaveOverride = (bytes, name) async {
          savedPdfBytes = bytes;
          return 'Downloads/Tranzfa/$name';
        };
        InvoicePdfService.debugShareOverride = (bytes, name, title) async {
          sharedPdfBytes = bytes;
          return true;
        };

        final png1x1 = Uint8List.fromList(
          base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
          ),
        );

        final service = BankingService()
          ..login('Adaobi Okafor', 'demo@tranzfa.ng');

        await tester.pumpWidget(
          _wrapWithApp(
            InvoiceGeneratorScreen(
              debugLogoPicker: () async => png1x1,
            ),
            bankService: service,
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('invoiceAiPromptInput')),
          'UI Design System 2 sprints for Bola Ventures at 45000 each',
        );
        await tester.tap(find.byKey(const Key('invoiceAiGenerateBtn')));
        await tester.pumpAndSettle();

        expect(capturedAuth, 'Bearer sk-proj-test-key-0001');
        expect(find.text('Bola Ventures'), findsOneWidget);
        expect(find.text('UI Design System'), findsOneWidget);

        await tester.ensureVisible(find.byKey(const Key('invoiceUploadLogoBtn')));
        await tester.tap(find.byKey(const Key('invoiceUploadLogoBtn')));
        await tester.pumpAndSettle();
        expect(find.text('Business Logo Attached'), findsOneWidget);

        await tester.ensureVisible(find.text('Create Invoice & Payment Link'));
        await tester.tap(find.text('Create Invoice & Payment Link'));
        await tester.pumpAndSettle();

        expect(savedPdfBytes, isNotNull);
        final pdfStr = latin1.decode(savedPdfBytes!, allowInvalid: true);
        expect(pdfStr, startsWith('%PDF-1.4'));
        expect(pdfStr, contains('/Subtype /Image'));
        expect(pdfStr, contains('NGN 90,000.00'));

        expect(find.byKey(const Key('invoiceViewPdfBtn')), findsOneWidget);
        await tester.ensureVisible(find.byKey(const Key('invoiceSharePdfBtn')));
        await tester.tap(find.byKey(const Key('invoiceSharePdfBtn')));
        await tester.pumpAndSettle();

        expect(sharedPdfBytes, isNotNull);
        expect(sharedPdfBytes!.length, savedPdfBytes!.length);
      },
    );
  });
}
