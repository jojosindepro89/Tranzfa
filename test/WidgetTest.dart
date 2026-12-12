import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tranzfa_bank/main.dart';
import 'package:tranzfa_bank/screens/DashboardScreen.dart';
import 'package:tranzfa_bank/screens/ForgotPasswordScreen.dart';
import 'package:tranzfa_bank/screens/LoginScreen.dart';
import 'package:tranzfa_bank/screens/OnboardingScreen.dart';
import 'package:tranzfa_bank/screens/SendMoneyScreen.dart';
import 'package:tranzfa_bank/services/BankingService.dart';
import 'package:tranzfa_bank/services/BiometricService.dart';

void main() {
  testWidgets(
    'TranzfaApp launches with full-page 3s auto-sliding OnboardingScreen, clean LoginScreen, and Forgot Password',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => BankingService(),
          child: const TranzfaApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(find.byKey(const Key('onboardingSlideImage_0')), findsOneWidget);
      expect(find.textContaining('01 / 04'), findsNothing);
      expect(find.text('Bank freely.\nRight from your phone.'), findsOneWidget);
      expect(find.text('Get started'), findsOneWidget);
      expect(find.text('I already have an account'), findsOneWidget);

      // Verify automatic 3-second sliding across all 4 stock slides
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(
        find.text('International\ntransactions made easy.'),
        findsOneWidget,
      );

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Your money stays\nlocked & safe.'), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(
        find.text('Smart AI banking\ndiscussions 24/7.'),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('I already have an account'));
      await tester.tap(find.text('I already have an account'));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.text('Open NUBAN'), findsNothing);
      expect(find.text('6-digit PIN'), findsNothing);
      expect(find.text('QUICK SERVICES'), findsNothing);
      expect(find.text('Log In'), findsOneWidget);
      expect(find.text('Continue with biometrics'), findsOneWidget);
      expect(find.text('SIGN IN WITH PIN'), findsOneWidget);
      expect(find.text('Create account'), findsOneWidget);

      await tester.ensureVisible(find.text('Forgot password?'));
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    },
  );

  testWidgets(
    'Minimizing pauses with biometric/password overlay to resume where stopped; complete exit logs out',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final bankService = BankingService();
      await tester.pumpWidget(
        ChangeNotifierProvider<BankingService>.value(
          value: bankService,
          child: const TranzfaApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('I already have an account'));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);

      // Sign in via demo PIN 1234
      await tester.ensureVisible(find.text('SIGN IN WITH PIN'));
      await tester.tap(find.text('SIGN IN WITH PIN'));
      await tester.pumpAndSettle();
      final sheetFields = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextField),
      );
      await tester.enterText(sheetFields.first, '1234');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in with PIN'));
      await tester.pumpAndSettle();

      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(bankService.isLoggedIn, isTrue);

      // Navigate to Transfer screen and enter an in-progress amount before minimizing
      TranzfaApp.navigatorKey.currentState?.push(
        MaterialPageRoute(
          builder: (_) => const SendMoneyScreen(initialTab: 2),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('transferAmountField')));
      await tester.enterText(
        find.byKey(const Key('transferAmountField')),
        '42500',
      );
      await tester.pumpAndSettle();

      // Minimize app -> requires biometric or password unlock while keeping route/input intact
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(bankService.isLoggedIn, isTrue);
      expect(bankService.requiresResumeUnlock, isTrue);
      expect(find.text('Session Paused'), findsOneWidget);
      expect(find.text('Unlock with Biometrics'), findsOneWidget);
      expect(find.text('Continue with Password'), findsOneWidget);

      // Unlock with biometrics and verify user continues right where they stopped
      BiometricService.testAuthenticateOverride = (_) async => true;
      addTearDown(() => BiometricService.testAuthenticateOverride = null);
      await tester.tap(find.byKey(const Key('resumeUnlockBiometricsBtn')));
      await tester.pumpAndSettle();

      expect(bankService.isLoggedIn, isTrue);
      expect(bankService.requiresResumeUnlock, isFalse);
      expect(find.text('Session Paused'), findsNothing);
      expect(find.byType(SendMoneyScreen), findsOneWidget);
      expect(find.text('42500'), findsOneWidget);

      // Minimize again and unlock using account password
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(bankService.requiresResumeUnlock, isTrue);
      await tester.enterText(
        find.byKey(const Key('resumeUnlockPasswordField')),
        'DemoPass123!',
      );
      await tester.tap(find.byKey(const Key('resumeUnlockPasswordBtn')));
      await tester.pumpAndSettle();

      expect(bankService.requiresResumeUnlock, isFalse);
      expect(find.byType(SendMoneyScreen), findsOneWidget);

      // Complete exit clears active session so reopening does not resume where stopped
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.detached);
      // Simulate reopening the app after complete exit (frames re-enable on resumed)
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(bankService.isLoggedIn, isFalse);
      expect(bankService.requiresResumeUnlock, isFalse);
      expect(find.text('Session Paused'), findsNothing);
      expect(find.byType(SendMoneyScreen), findsNothing);
      expect(find.byType(LoginScreen), findsOneWidget);
    },
  );
}
