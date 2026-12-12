import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tranzfa_bank/models/BankingModels.dart';
import 'package:tranzfa_bank/screens/SendMoneyScreen.dart';
import 'package:tranzfa_bank/services/AiService.dart';
import 'package:tranzfa_bank/services/ApiService.dart';
import 'package:tranzfa_bank/services/BankingService.dart';
import 'package:tranzfa_bank/services/CoreBankingService.dart';
import 'package:tranzfa_bank/services/SecurityService.dart';

void main() {
  tearDown(() {
    ApiService.baseUrl = '';
    ApiService.authBaseUrl = '';
    AiService.resetDebugState();
  });

  group('SecurityService cryptography & validation', () {
    test('sha256Hex matches FIPS 180-4 test vectors', () {
      expect(
        SecurityService.sha256Hex(utf8.encode('abc')),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
      expect(
        SecurityService.sha256Hex(utf8.encode('')),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
    });

    test('hashSecret & constantTimeEquals enforce salted equality', () {
      final saltA = SecurityService.generateSecureHex(16);
      final saltB = SecurityService.generateSecureHex(16);
      expect(saltA, isNot(saltB));

      final digestA = SecurityService.hashSecret('7391', saltA);
      final digestB = SecurityService.hashSecret('7391', saltB);
      expect(digestA, isNot(digestB));
      expect(SecurityService.verifySecret('7391', saltA, digestA), isTrue);
      expect(SecurityService.verifySecret('7392', saltA, digestA), isFalse);
      expect(SecurityService.constantTimeEquals('abc', 'abc'), isTrue);
      expect(SecurityService.constantTimeEquals('abc', 'abd'), isFalse);
      expect(SecurityService.constantTimeEquals('abc', 'ab'), isFalse);
    });

    test('isAllowedEndpointUri rejects cleartext remote URLs and credentials', () {
      expect(
        SecurityService.isAllowedEndpointUri('https://api.tranzfa.ng'),
        isTrue,
      );
      expect(
        SecurityService.isAllowedEndpointUri('http://api.tranzfa.ng'),
        isFalse,
      );
      expect(
        SecurityService.isAllowedEndpointUri('https://user:pass@api.tranzfa.ng'),
        isFalse,
      );
      expect(
        SecurityService.isAllowedEndpointUri('javascript:alert(1)'),
        isFalse,
      );
      expect(
        SecurityService.isAllowedEndpointUri(
          'http://127.0.0.1:8080',
          allowLoopback: false,
        ),
        isFalse,
      );
      expect(
        SecurityService.isAllowedEndpointUri(
          'http://127.0.0.1:8080',
          allowLoopback: true,
        ),
        isTrue,
      );
    });

    test('PIN strength, password complexity, and input sanitizer enforce rules', () {
      expect(SecurityService.isWeakPin('1234'), isTrue);
      expect(SecurityService.isWeakPin('0000'), isTrue);
      expect(SecurityService.isWeakPin('4321'), isTrue);
      expect(SecurityService.isWeakPin('2580'), isTrue);
      expect(SecurityService.isWeakPin('8492'), isFalse);

      expect(SecurityService.passwordPolicyError('short1A'), isNotNull);
      expect(SecurityService.passwordPolicyError('alllowercase1'), isNotNull);
      expect(SecurityService.passwordPolicyError('NoDigitsHere'), isNotNull);
      expect(SecurityService.passwordPolicyError('BankVault2026'), isNull);

      expect(
        SecurityService.sanitizeTextInput('Rent\x00Payment\x07', maxLength: 8),
        'Rent Pay',
      );
    });

    test('AuthRateLimiter locks after max attempts and clears on success', () {
      var clock = DateTime(2026, 12, 11, 12, 0);
      final limiter = AuthRateLimiter(
        maxAttempts: 5,
        baseCooldown: const Duration(seconds: 30),
        now: () => clock,
      );

      for (int i = 0; i < 4; i++) {
        expect(limiter.recordFailure(), Duration.zero);
        expect(limiter.isLocked, isFalse);
      }
      final lockout = limiter.recordFailure();
      expect(lockout.inSeconds, 30);
      expect(limiter.isLocked, isTrue);

      clock = clock.add(const Duration(seconds: 31));
      expect(limiter.isLocked, isFalse);
      limiter.recordSuccess();
      expect(limiter.failedAttempts, 0);
    });
  });

  group('Endpoint & BankingService hardening', () {
    test('ApiService and AiService reject insecure http endpoints', () {
      expect(
        () => ApiService.setCustomBaseUrl('http://api.tranzfa.ng'),
        throwsArgumentError,
      );
      expect(
        () => AiService.configureOpenAiForDebug(
          apiKey: 'test',
          baseUrl: 'http://api.openai.com/v1',
        ),
        throwsArgumentError,
      );
    });

    test('BankingService rejects weak PINs, hashes secrets, enforces limits, and wipes on logout', () async {
      final service = BankingService()..login('Adaobi Okafor', 'demo@tranzfa.ng');

      expect(service.updateTransactionPin('1234'), isNotNull);
      expect(service.updateTransactionPin('0000'), isNotNull);
      expect(service.updateTransactionPin('8492'), isNull);
      expect(service.verifyTransactionPin('1234'), isFalse);
      expect(service.verifyTransactionPin('8492'), isTrue);

      final quote = await service.requestFxQuote(
        sourceCurrency: 'NGN',
        destinationCurrency: 'USD',
        amount: 50000,
      );
      expect(quote, isNotNull);
      expect(await service.executeFxConversion(quote!.quoteId, pin: '1234'), isFalse);

      service.updateTransactionLimits(dailyLimit: 20000, singleLimit: 10000);
      final limitBlocked = await service.executeTranzfaTransfer(
        rail: RailType.interbankNip,
        accountNumber: '0123456789',
        bankCode: '058',
        bankName: 'GTBank',
        recipientName: 'Recipient',
        amount: 15000,
      );
      expect(limitBlocked.success, isFalse);
      expect(limitBlocked.message, contains('limit'));

      service.logout();
      expect(service.isLoggedIn, isFalse);
      expect(service.userBvn, isEmpty);
      expect(service.userNin, isEmpty);
      expect(service.cards, isEmpty);
    });

    test('BankingService rate-limits repeated failed PIN checks', () {
      final service = BankingService()..login('Adaobi Okafor', 'demo@tranzfa.ng');
      for (int i = 0; i < 5; i++) {
        expect(service.verifyTransactionPin('9999'), isFalse);
      }
      expect(service.pinRateLimiter.isLocked, isTrue);
      // Even correct PIN is blocked until cooldown elapses.
      expect(service.verifyTransactionPin('1234'), isFalse);
    });

    testWidgets('SendMoneyScreen does not pre-fill 1234 PIN in authorization sheet', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final service = BankingService()..login('Adaobi Okafor', 'demo@tranzfa.ng');
      await tester.pumpWidget(
        ChangeNotifierProvider<BankingService>.value(
          value: service,
          child: const MaterialApp(
            home: SendMoneyScreen(initialTab: 1),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('₦5k'));
      await tester.tap(find.text('₦5k'));
      await tester.pump();
      await tester.ensureVisible(find.text('Review transfer'));
      await tester.tap(find.text('Review transfer'));
      await tester.pumpAndSettle();

      expect(find.text('Authorize transfer'), findsOneWidget);
      final pinField = tester.widget<TextField>(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(TextField),
        ),
      );
      expect(pinField.controller?.text, isEmpty);

      await tester.tap(find.text('Confirm transfer'));
      await tester.pump();
      expect(find.text('Incorrect transaction PIN.'), findsOneWidget);
    });

    test('CoreBankingService and ApiService fail closed when disconnected or unauthenticated', () async {
      ApiService.clearSession();
      final transferRes = await CoreBankingService.executeInterbankTransfer(
        accountNumber: '0123456789',
        bankCode: '058',
        bankName: 'GTBank',
        recipientName: 'Adaobi Okafor',
        amount: 2500,
      );
      expect(transferRes.success, isFalse);
      expect(transferRes.message, contains('Authenticated'));

      final fxRes = await ApiService.executeFxConversion(
        quoteId: 'qt1',
        pin: '1234',
      );
      expect(fxRes['success'], isFalse);

      final cardRes = await ApiService.issuePaymentCard(
        cardBrand: 'VERVE',
        cardType: 'VIRTUAL',
        cardholderName: 'Adaobi Okafor',
      );
      expect(cardRes['success'], isFalse);
      expect(await ApiService.refreshSession(), isFalse);
    });
  });
}
