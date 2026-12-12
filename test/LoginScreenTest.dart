import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:tranzfa_bank/models/BankingModels.dart';
import 'package:tranzfa_bank/screens/DashboardScreen.dart';
import 'package:tranzfa_bank/screens/KycVerificationScreen.dart';
import 'package:tranzfa_bank/screens/LoginScreen.dart';
import 'package:tranzfa_bank/screens/SignupFlowScreen.dart';
import 'package:tranzfa_bank/services/ApiService.dart';
import 'package:tranzfa_bank/services/BankingService.dart';
import 'package:tranzfa_bank/services/SecureVaultService.dart';
import 'package:tranzfa_bank/widgets/TranzfaKycDocumentPicker.dart';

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

  testWidgets('Signup OTP dialog disposes controller cleanly after Verify 123456', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    ApiService.testInitiatePhoneOverride = (_) async => {
          'success': true,
          'message': 'Code sent.',
        };
    ApiService.testVerifyRegistrationOtpOverride = ({
      required String phone,
      required String otp,
    }) async =>
        {
          'success': otp == '123456',
          'verificationToken': 'ver_test_token',
        };
    addTearDown(() {
      ApiService.testInitiatePhoneOverride = null;
      ApiService.testVerifyRegistrationOtpOverride = null;
    });

    await tester.pumpWidget(_wrapWithApp(const SignupFlowScreen()));
    await tester.pumpAndSettle();

    // Enter 10-digit Nigerian phone number via native phone TextField (no custom keypad)
    expect(find.byKey(const Key('signupPhoneField')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('signupPhoneField')),
      '8031234567',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Verify your phone'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('signupOtpDialogField')),
      '123456',
    );
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Tell us about yourself'), findsOneWidget);
  });

  testWidgets('Selecting WhatsApp verification sends WHATSAPP channel to initiate-phone', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    String? sentChannel;
    ApiService.setCustomBaseUrl('http://127.0.0.1:8080');
    ApiService.testAuthPostOverride = (_, __, body) async {
      final map = jsonDecode(body) as Map<String, dynamic>;
      sentChannel = map['channel']?.toString();
      return http.Response(
        jsonEncode({'status': 'success', 'message': 'Code sent via WhatsApp'}),
        200,
      );
    };
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
      ApiService.testAuthPostOverride = null;
      ApiService.baseUrl = '';
      ApiService.authBaseUrl = '';
    });

    await tester.pumpWidget(_wrapWithApp(const SignupFlowScreen()));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('signupChannelWhatsappBtn')));
    await tester.tap(find.byKey(const Key('signupChannelWhatsappBtn')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('signupPhoneField')),
      '8031234567',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(sentChannel, 'WHATSAPP');
    expect(find.text('6 digit WhatsApp code'), findsOneWidget);
  });

  test('initiatePhoneRegistration distinguishes loopback, timeout, validation, and HTTP errors', () async {
    addTearDown(() {
      ApiService.testAuthPostOverride = null;
      ApiService.baseUrl = '';
      ApiService.authBaseUrl = '';
    });

    ApiService.setCustomBaseUrl('http://127.0.0.1:8080');

    ApiService.testAuthPostOverride = (_, __, ___) async => http.Response(
          jsonEncode({
            'status': 'error',
            'message': 'Request validation failed',
            'data': {'phone': 'Phone number must be valid E.164'},
          }),
          400,
        );
    final validationRes = await ApiService.initiatePhoneRegistration('+234803');
    expect(validationRes['success'], isFalse);
    expect(validationRes['message'], 'Phone number must be valid E.164');

    ApiService.testAuthPostOverride = (_, __, ___) async =>
        http.Response('<html>Bad Gateway</html>', 502);
    final htmlRes = await ApiService.initiatePhoneRegistration('+2348031234567');
    expect(htmlRes['success'], isFalse);
    expect(htmlRes['message'], contains('HTTP 502'));

    ApiService.testAuthPostOverride = (_, __, ___) async =>
        throw TimeoutException('Timed out');
    final timeoutRes = await ApiService.initiatePhoneRegistration('+2348031234567');
    expect(timeoutRes['success'], isFalse);
    expect(timeoutRes['message'], contains('too long to respond'));

    ApiService.testAuthPostOverride = (_, __, ___) async =>
        throw Exception('Connection refused');
    final loopbackRes = await ApiService.initiatePhoneRegistration('+2348031234567');
    expect(loopbackRes['success'], isFalse);
    expect(loopbackRes['message'], contains('adb reverse tcp:8080 tcp:8080'));

    ApiService.setCustomBaseUrl('https://api.tranzfa.io');
    final remoteRes = await ApiService.initiatePhoneRegistration('+2348031234567');
    expect(remoteRes['success'], isFalse);
    expect(remoteRes['message'], contains('Check your connection'));
  });

  testWidgets('Live signed-in session without user PIN automatically prompts Dashboard PIN creation', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
      ApiService.testAuthPostOverride = null;
      ApiService.clearSession();
      ApiService.baseUrl = '';
      ApiService.authBaseUrl = '';
      SecureVaultService.resetForTest();
    });

    SecureVaultService.resetForTest();
    ApiService.setCustomBaseUrl('http://127.0.0.1:8080');
    ApiService.setSessionForTest('test_jwt_token');

    String? postedPath;
    Map<String, dynamic>? postedBody;
    ApiService.testAuthPostOverride = (uri, _, body) async {
      postedPath = uri.path;
      postedBody = jsonDecode(body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({'status': 'success', 'message': 'Transaction PIN updated.'}),
        200,
      );
    };

    final bankService = BankingService();
    bankService.login('Joseph Bassey', 'jbassey96@gmail.com');
    bankService.applyServerProfile({
      'customerId': 3,
      'fullName': 'Joseph Bassey',
      'email': 'jbassey96@gmail.com',
      'isPinSet': false,
      'primaryAccountBalance': 10000000.0,
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<BankingService>.value(
        value: bankService,
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Create Your User PIN'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('pinSetupPrimaryField')),
      '4829',
    );
    await tester.enterText(
      find.byKey(const Key('pinSetupConfirmField')),
      '4829',
    );
    await tester.ensureVisible(find.byKey(const Key('pinSetupSaveBtn')));
    await tester.tap(find.byKey(const Key('pinSetupSaveBtn')));
    await tester.pumpAndSettle();

    expect(postedPath, '/api/v1/auth/pin/set');
    expect(postedBody?['pin'], '4829');
    expect(postedBody?['confirmPin'], '4829');
    expect(bankService.isPinSet, isTrue);
    expect(SecureVaultService.isPinSet, isTrue);
    expect(find.text('Create Your User PIN'), findsNothing);
  });

  testWidgets('Returning live session with already-set PIN never re-prompts PIN creation', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
      ApiService.clearSession();
      ApiService.baseUrl = '';
      ApiService.authBaseUrl = '';
      SecureVaultService.resetForTest();
    });

    SecureVaultService.resetForTest();
    ApiService.setCustomBaseUrl('http://127.0.0.1:8080');
    ApiService.setSessionForTest('test_jwt_token');

    final bankService = BankingService();
    bankService.login('Joseph Bassey', 'jbassey96@gmail.com');
    bankService.applyServerProfile({
      'customerId': 3,
      'fullName': 'Joseph Bassey',
      'email': 'jbassey96@gmail.com',
      'pinSet': true,
      'primaryAccountBalance': 10000000.0,
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<BankingService>.value(
        value: bankService,
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(bankService.isPinSet, isTrue);
    expect(SecureVaultService.isPinSet, isTrue);
    expect(find.text('Create Your User PIN'), findsNothing);
  });

  testWidgets('Selecting Voice Call verification sends VOICE channel to initiate-phone', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    String? sentChannel;
    ApiService.setCustomBaseUrl('http://127.0.0.1:8080');
    ApiService.testAuthPostOverride = (_, __, body) async {
      final map = jsonDecode(body) as Map<String, dynamic>;
      sentChannel = map['channel']?.toString();
      return http.Response(
        jsonEncode({'status': 'success', 'message': 'Voice call triggered'}),
        200,
      );
    };
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
      ApiService.testAuthPostOverride = null;
      ApiService.baseUrl = '';
      ApiService.authBaseUrl = '';
    });

    await tester.pumpWidget(_wrapWithApp(const SignupFlowScreen()));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('signupChannelVoiceBtn')));
    await tester.tap(find.byKey(const Key('signupChannelVoiceBtn')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('signupPhoneField')),
      '8031234567',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(sentChannel, 'VOICE');
    expect(find.text('6 digit Voice Call code'), findsOneWidget);
  });

  testWidgets('Signup Step 2 enforces 11-digit BVN, opens calendar DOB picker, and uploads Nigerian ID', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    Map<String, dynamic>? createPayload;
    ApiService.setCustomBaseUrl('http://127.0.0.1:8080');
    ApiService.testInitiatePhoneOverride = (phone, {String channel = 'SMS'}) async => {
          'success': true,
          'channel': channel,
        };
    ApiService.testVerifyRegistrationOtpOverride = ({
      required String phone,
      required String otp,
    }) async =>
        {
          'success': otp == '123456',
          'verificationToken': 'ver_test_kyc',
        };
    ApiService.testAuthPostOverride = (_, path, body) async {
      createPayload = jsonDecode(body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({'status': 'error', 'message': 'Payload inspected'}),
        400,
      );
    };
    TranzfaKycDocumentPicker.testPickOverride = (title) async =>
        const TranzfaPickedKycDoc(
          name: 'passport_front.jpg',
          mimeType: 'image/jpeg',
          dataUri: 'data:image/jpeg;base64,dGVzdA==',
        );
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
      ApiService.testInitiatePhoneOverride = null;
      ApiService.testVerifyRegistrationOtpOverride = null;
      ApiService.testAuthPostOverride = null;
      TranzfaKycDocumentPicker.testPickOverride = null;
      ApiService.baseUrl = '';
      ApiService.authBaseUrl = '';
    });

    await tester.pumpWidget(_wrapWithApp(const SignupFlowScreen()));
    await tester.pumpAndSettle();

    // Complete Step 1 via native phone field
    await tester.enterText(
      find.byKey(const Key('signupPhoneField')),
      '08031234567',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('signupOtpDialogField')),
      '123456',
    );
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();

    // Fill name, email, password; omit BVN -> rejected before network call
    final step2Fields = find.byType(TextField);
    await tester.enterText(step2Fields.at(0), 'Adaobi Okafor');
    await tester.enterText(step2Fields.at(1), 'adaobi@tranzfa.ng');
    await tester.enterText(step2Fields.at(2), 'StrongPass!9');

    // Open calendar picker on DOB field and confirm default date
    await tester.ensureVisible(find.byKey(const Key('signupDobField')));
    await tester.tap(find.byKey(const Key('signupDobField')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    final dobField = tester.widget<TextField>(find.byKey(const Key('signupDobField')));
    expect(
      RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(dobField.controller!.text),
      isTrue,
    );

    final createBtn = find.text('Create account');
    await tester.ensureVisible(createBtn);
    await tester.tap(createBtn);
    await tester.pumpAndSettle();
    expect(createPayload, isNull);
    expect(
      find.text('Your 11-digit BVN is required to create a Nigerian digital bank account.'),
      findsOneWidget,
    );

    // Enter valid 11-digit BVN and attach Nigerian Intl. Passport
    await tester.ensureVisible(find.byKey(const Key('signupBvnField')));
    await tester.enterText(
      find.byKey(const Key('signupBvnField')),
      '22123456789',
    );
    await tester.ensureVisible(find.byKey(const Key('signupDocChip_PASSPORT')));
    await tester.tap(find.byKey(const Key('signupDocChip_PASSPORT')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('signupDocNumberField')));
    await tester.enterText(
      find.byKey(const Key('signupDocNumberField')),
      'A50099112',
    );
    await tester.ensureVisible(find.byKey(const Key('signupDocFrontBtn')));
    await tester.tap(find.byKey(const Key('signupDocFrontBtn')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(createBtn);
    await tester.tap(createBtn);
    await tester.pumpAndSettle();

    expect(createPayload, isNotNull);
    expect(createPayload!['bvnOrNin'], '22123456789');
    expect(createPayload!['dateOfBirth'], dobField.controller!.text);
    expect(createPayload!['documentType'], 'PASSPORT');
    expect(createPayload!['documentNumber'], 'A50099112');
    expect(createPayload!['documentUrl'], 'data:image/jpeg;base64,dGVzdA==');
  });

  testWidgets('KycVerificationScreen uploads NIN/License/Passport copies via API and confirms PENDING CBS', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    Map<String, dynamic>? uploadedPayload;
    ApiService.setCustomBaseUrl('http://127.0.0.1:8080');
    ApiService.testAuthPostOverride = (uri, __, body) async {
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      if (uri.path == '/api/v1/auth/login') {
        return http.Response(
          jsonEncode({
            'status': 'success',
            'data': {
              'accessToken': 'jwt_kyc_test',
              'refreshToken': 'ref_kyc_test',
            },
          }),
          200,
        );
      }
      uploadedPayload = decoded;
      return http.Response(
        jsonEncode({
          'status': 'success',
          'message': 'Uploaded',
          'data': {
            'customerId': 'cust_1',
            'fullName': 'Adaobi Okafor',
            'firstName': 'Adaobi',
            'email': 'adaobi@tranzfa.ng',
            'kycTier': 1,
          },
        }),
        200,
      );
    };
    TranzfaKycDocumentPicker.testPickOverride = (title) async =>
        TranzfaPickedKycDoc(
          name: title.contains('Back') ? 'license_back.png' : 'license_front.png',
          mimeType: 'image/png',
          dataUri: title.contains('Back')
              ? 'data:image/png;base64,YmFjaw=='
              : 'data:image/png;base64,ZnJvbnQ=',
        );
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
      ApiService.clearSession();
      ApiService.testAuthPostOverride = null;
      TranzfaKycDocumentPicker.testPickOverride = null;
      ApiService.baseUrl = '';
      ApiService.authBaseUrl = '';
    });

    await ApiService.loginFactor1(
      email: 'adaobi@tranzfa.ng',
      password: 'Password123!',
    );

    await tester.pumpWidget(
      _wrapWithApp(const KycVerificationScreen(targetTier: KycTierLevel.tier2)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Driver License'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('kycDocNumberField')),
      'LAG99887766',
    );
    await tester.enterText(
      find.byKey(const Key('kycBvnField')),
      '22123456789',
    );
    await tester.ensureVisible(find.text('Continue to Document Upload'));
    await tester.tap(find.text('Continue to Document Upload'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('kycUploadFrontBtn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('kycUploadBackBtn')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('kycSubmitDocsBtn')));
    await tester.tap(find.byKey(const Key('kycSubmitDocsBtn')));
    await tester.pumpAndSettle();

    expect(uploadedPayload, isNotNull);
    expect(uploadedPayload!['documentType'], 'DRIVERS_LICENSE');
    expect(uploadedPayload!['documentNumber'], 'LAG99887766');
    expect(uploadedPayload!['bvnOrNin'], '22123456789');
    expect(uploadedPayload!['documentUrl'], 'data:image/png;base64,ZnJvbnQ=');
    expect(uploadedPayload!['documentBackUrl'], 'data:image/png;base64,YmFjaw==');
    expect(find.text('Documents Saved for CBS'), findsOneWidget);
    expect(find.text('PENDING CBS'), findsOneWidget);
  });

  testWidgets('Demo login button and demo credentials work offline even when AUTH_API_BASE_URL is configured', (tester) async {
    var networkCalled = false;
    ApiService.setCustomBaseUrl('http://127.0.0.1:8080');
    ApiService.testAuthPostOverride = (_, __, ___) async {
      networkCalled = true;
      return http.Response(jsonEncode({'message': 'Unreachable'}), 503);
    };
    addTearDown(() {
      ApiService.clearSession();
      ApiService.testAuthPostOverride = null;
      ApiService.baseUrl = '';
      ApiService.authBaseUrl = '';
    });

    await tester.pumpWidget(_wrapWithApp(const LoginScreen()));
    await tester.pumpAndSettle();

    final demoButton = find.text('Demo Login (demo@tranzfa.test)');
    expect(demoButton, findsOneWidget);
    await tester.ensureVisible(demoButton);
    await tester.tap(demoButton);
    await tester.pumpAndSettle();

    expect(networkCalled, isFalse);
    expect(find.byType(DashboardScreen), findsOneWidget);

    final demoBank = BankingService()..login('Demo User', 'demo@tranzfa.test');
    final txResult = await demoBank.executeTranzfaTransfer(
      rail: RailType.interbankNip,
      accountNumber: '0123456789',
      bankCode: '058',
      bankName: 'GTBank',
      recipientName: 'Oluwaseun Adeyemi',
      amount: 1500,
    );
    expect(txResult.success, isTrue);
    expect(networkCalled, isFalse);
  });
}
