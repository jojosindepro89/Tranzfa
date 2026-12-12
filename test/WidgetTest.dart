import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tranzfa_bank/main.dart';
import 'package:tranzfa_bank/screens/DashboardScreen.dart';
import 'package:tranzfa_bank/screens/ForgotPasswordScreen.dart';
import 'package:tranzfa_bank/screens/LoginScreen.dart';
import 'package:tranzfa_bank/screens/OnboardingScreen.dart';
import 'package:tranzfa_bank/screens/SendMoneyScreen.dart';
import 'package:tranzfa_bank/screens/SignupFlowScreen.dart';
import 'package:tranzfa_bank/services/BankingService.dart';
import 'package:tranzfa_bank/services/BiometricService.dart';
import 'package:tranzfa_bank/services/SecureVaultService.dart';

void main() {
  setUp(() {
    SecureVaultService.resetForTest();
    BiometricService.testAuthenticateOverride = null;
    BiometricService.testCanAuthenticateOverride = null;
  });

  tearDown(() {
    SecureVaultService.resetForTest();
    BiometricService.testAuthenticateOverride = null;
    BiometricService.testCanAuthenticateOverride = null;
  });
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
    'Returning from background removes Session Paused and pops biometrics automatically; cancelled fallback allows password unlock and detached returns to LoginScreen',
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

      // Minimize app -> coming back automatically prompts biometrics without Session Paused
      var biometricPrompts = 0;
      BiometricService.testCanAuthenticateOverride = () async => true;
      BiometricService.testAuthenticateOverride = (_) async {
        biometricPrompts++;
        return true;
      };
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(biometricPrompts, 1);
      expect(bankService.isLoggedIn, isTrue);
      expect(bankService.requiresResumeUnlock, isFalse);
      expect(find.text('Session Paused'), findsNothing);
      expect(find.byType(SendMoneyScreen), findsOneWidget);
      expect(find.text('42500'), findsOneWidget);

      // Minimize again and simulate cancelling auto-biometrics -> fallback password unlock works cleanly
      BiometricService.testAuthenticateOverride = (_) async => false;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(bankService.requiresResumeUnlock, isTrue);
      expect(find.text('Session Paused'), findsNothing);
      await tester.enterText(
        find.byKey(const Key('resumeUnlockPasswordField')),
        'DemoPass123!',
      );
      await tester.tap(find.byKey(const Key('resumeUnlockPasswordBtn')));
      await tester.pumpAndSettle();

      expect(bankService.requiresResumeUnlock, isFalse);
      expect(find.byType(SendMoneyScreen), findsOneWidget);

      // Complete exit clears active session so reopening returns to LoginScreen
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.detached);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(bankService.isLoggedIn, isFalse);
      expect(bankService.requiresResumeUnlock, isFalse);
      expect(find.text('Session Paused'), findsNothing);
      expect(find.byType(SendMoneyScreen), findsNothing);
      expect(find.byType(LoginScreen), findsOneWidget);
    },
  );

  testWidgets(
    'Registered user skips Onboarding directly to LoginScreen with saved password, auto-biometrics, and Back to Get started',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await SecureVaultService.saveRegisteredAccount(
        identifier: 'jbassey96@gmail.com',
        fullName: 'Joseph Bassey',
        password: 'SavedPassword1!',
        biometricsEnabled: true,
        isPinSet: false,
      );

      var autoBioCalled = false;
      BiometricService.testCanAuthenticateOverride = () async => true;
      BiometricService.testAuthenticateOverride = (_) async {
        autoBioCalled = true;
        return false; // Cancel so user stays on LoginScreen to inspect fields & Back button
      };

      final bankService = BankingService();
      await tester.pumpWidget(
        ChangeNotifierProvider<BankingService>.value(
          value: bankService,
          child: const TranzfaApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(autoBioCalled, isTrue);
      expect(find.byType(OnboardingScreen), findsNothing);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('jbassey96@gmail.com'), findsOneWidget);
      final passwordField = tester.widget<TextField>(
        find.descendant(
          of: find.byType(LoginScreen),
          matching: find.byWidgetPredicate(
            (w) => w is TextField && w.obscureText,
          ),
        ),
      );
      expect(passwordField.controller?.text, 'SavedPassword1!');

      // Tapping Back returns to OnboardingScreen so user can tap Get started
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingScreen), findsOneWidget);

      await tester.ensureVisible(find.text('Get started'));
      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();
      expect(find.byType(SignupFlowScreen), findsOneWidget);
    },
  );
}
