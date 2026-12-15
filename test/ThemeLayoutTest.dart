import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tranzfa_bank/screens/CardlessWithdrawalScreen.dart';
import 'package:tranzfa_bank/screens/BillsScreen.dart';
import 'package:tranzfa_bank/screens/CardsScreen.dart';
import 'package:tranzfa_bank/screens/DashboardScreen.dart';
import 'package:tranzfa_bank/screens/ForgotPasswordScreen.dart';
import 'package:tranzfa_bank/screens/InvoiceGeneratorScreen.dart';
import 'package:tranzfa_bank/screens/KycOverviewScreen.dart';
import 'package:tranzfa_bank/screens/LifestyleCollectionsScreen.dart';
import 'package:tranzfa_bank/screens/AiAssistantScreen.dart';
import 'package:tranzfa_bank/screens/LoginScreen.dart';
import 'package:tranzfa_bank/screens/NotificationsScreen.dart';
import 'package:tranzfa_bank/screens/TranzfaSavingsScreen.dart';
import 'package:tranzfa_bank/screens/OnboardingScreen.dart';
import 'package:tranzfa_bank/screens/PersonalDetailsScreen.dart';
import 'package:tranzfa_bank/screens/ProfileScreen.dart';
import 'package:tranzfa_bank/screens/SelfServiceScreens.dart';
import 'package:tranzfa_bank/screens/SendMoneyScreen.dart';
import 'package:tranzfa_bank/screens/SignupFlowScreen.dart';
import 'package:tranzfa_bank/screens/SupportCenterScreen.dart';
import 'package:tranzfa_bank/screens/TransactionHistoryScreen.dart';
import 'package:tranzfa_bank/screens/TransactionReceiptScreen.dart';
import 'package:tranzfa_bank/screens/TranzfaGlobalScreen.dart';
import 'package:tranzfa_bank/services/BankingService.dart';
import 'package:tranzfa_bank/theme/AppTheme.dart';

void main() {
  final cases = <(String, Widget Function())>[
    ('OnboardingScreen', () => const OnboardingScreen()),
    ('LoginScreen', () => const LoginScreen()),
    ('ForgotPasswordScreen', () => const ForgotPasswordScreen()),
    ('SignupFlowScreen', () => const SignupFlowScreen()),
    ('DashboardScreen', () => const DashboardScreen()),
    ('BillsScreen', () => const BillsScreen()),
    ('SendMoneyScreen hub', () => const SendMoneyScreen()),
    ('SendMoneyScreen Other Banks form', () => const SendMoneyScreen(initialTab: 2)),
    ('SendMoneyScreen Bulk', () => const SendMoneyScreen(initialTab: 4)),
    ('CardsScreen', () => const CardsScreen()),
    ('TranzfaGlobalScreen', () => const TranzfaGlobalScreen(asNavTab: true)),
    ('InvoiceGeneratorScreen', () => const InvoiceGeneratorScreen()),
    ('TranzfaSavingsScreen', () => const TranzfaSavingsScreen()),
    ('CardlessWithdrawalScreen', () => const CardlessWithdrawalScreen()),
    ('LifestyleCollectionsScreen', () => const LifestyleCollectionsScreen()),
    ('AiAssistantScreen', () => const AiAssistantScreen()),
    ('BeneficiariesScreen', () => const BeneficiariesScreen()),
    ('StandingInstructionsScreen', () => const StandingInstructionsScreen()),
    ('SoftTokenScreen', () => const SoftTokenScreen()),
    ('TransactionLimitsScreen', () => const TransactionLimitsScreen()),
    ('DisputesScreen', () => const DisputesScreen()),
    ('SupportCenterScreen', () => const SupportCenterScreen()),
    ('NotificationsScreen', () => const NotificationsScreen()),
    ('TransactionHistoryScreen', () => const TransactionHistoryScreen()),
    ('KycOverviewScreen', () => const KycOverviewScreen()),
    ('ProfileScreen', () => const ProfileScreen()),
    ('PersonalDetailsScreen', () => const PersonalDetailsScreen()),
    (
      'TransactionReceiptScreen',
      () => const TransactionReceiptScreen(
            recipientName: 'Oluwaseun Adeyemi',
            bankName: 'GTBank',
            amount: 25000,
            transactionRef: 'KM-2506140914821',
            dateTimeText: '14 June 2025',
            transactionFee: '₦10.75',
          ),
    ),
  ];

  for (final entry in cases) {
    testWidgets(
      '${entry.$1} renders without overflow under Dark & Light themes at 344dp width',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(344, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final bank = BankingService()
          ..login('Ada Okafor', 'demo@tranzfa.test')
          ..applyServerProfile({
            'customerId': 'demo_001',
            'fullName': 'Ada Okafor',
            'firstName': 'Ada',
            'email': 'demo@tranzfa.test',
            'primaryAccountBalance': 250000.0,
            'primaryAccountNumber': '2048591823',
          });

        for (final mode in [ThemeMode.dark, ThemeMode.light]) {
          await tester.pumpWidget(
            ChangeNotifierProvider<BankingService>.value(
              value: bank,
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                darkTheme: AppTheme.darkTheme,
                themeMode: mode,
                home: entry.$2(),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(
            tester.takeException(),
            isNull,
            reason: 'Failed on ${entry.$1} ($mode)',
          );
        }
      },
    );
  }
}
