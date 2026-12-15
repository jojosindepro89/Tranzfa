import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:tranzfa_bank/models/BankingModels.dart';
import 'package:tranzfa_bank/screens/BillsScreen.dart';
import 'package:tranzfa_bank/services/BankingService.dart';
import 'package:tranzfa_bank/services/VtuService.dart';
import 'package:tranzfa_bank/theme/AppTheme.dart';
import 'package:tranzfa_bank/widgets/VtuBrandLogo.dart';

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
  setUp(() {
    VtuService.clearCatalog();
    VtuService.resetVtuDebugConfig();
  });

  tearDown(() {
    VtuService.clearCatalog();
    VtuService.resetVtuDebugConfig();
  });

  group('BillsScreen', () {
    testWidgets('shows unified inline Bills & Top Up hub with only 4 categories and clean empty states', (tester) async {
      await tester.pumpWidget(_wrapWithBanking(const BillsScreen()));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Bills & Top Up'), findsOneWidget);
      expect(find.text('Airtime'), findsOneWidget);
      expect(find.text('Data'), findsOneWidget);
      expect(find.text('Electricity'), findsOneWidget);
      expect(find.text('Cable TV'), findsOneWidget);

      for (final removedLabel in [
        'Water',
        'Internet',
        'Education',
        'Betting',
        'Streams',
        'Solar',
        'Waste',
        'Toll & Tax',
        'More',
        'LIFESTYLE & ENTERTAINMENT',
        'GOVERNMENT & PUBLIC SERVICES',
        'BILL SERVICES',
        '0 ACTIVE',
        'No scheduled auto bills',
      ]) {
        expect(find.text(removedLabel), findsNothing);
      }

      expect(find.text('₦100'), findsOneWidget);
      expect(find.text('₦1,000'), findsOneWidget);
      expect(find.text('No bill providers available yet'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('No recent bill payments'), findsOneWidget);
      expect(find.text('View All'), findsNothing);
      expect(find.text('Pay Now'), findsOneWidget);

      expect(find.textContaining('Ikeja Electric'), findsNothing);
      expect(find.textContaining('Spectranet'), findsNothing);
      expect(find.textContaining('EKEDC'), findsNothing);
      expect(find.textContaining('DSTV Premium'), findsNothing);
      expect(find.textContaining('Utility Promo'), findsNothing);
      expect(find.text('08031234567'), findsNothing);
      expect(find.text('45019283741'), findsNothing);
      expect(find.text('7019284019'), findsNothing);
    });

    testWidgets('switches inline to Electricity and Cable TV verification fields cleanly', (tester) async {
      await tester.pumpWidget(_wrapWithBanking(const BillsScreen()));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Electricity'));
      await tester.tap(find.text('Electricity'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Prepaid'), findsOneWidget);
      expect(find.text('Postpaid'), findsOneWidget);
      expect(find.text('Meter Number'), findsOneWidget);
      expect(find.text('Verify'), findsOneWidget);
      expect(find.text('₦10,000'), findsOneWidget);

      await tester.ensureVisible(find.text('Cable TV'));
      await tester.tap(find.text('Cable TV'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('SmartCard or IUC Number'), findsOneWidget);
      expect(find.text('Verify'), findsOneWidget);
    });

    testWidgets('renders installed providers, packages, scheduled bills, and history', (tester) async {
      VtuService.setProviders(VtuCategory.data, [
        VtuProvider(
          id: 'main_net',
          name: 'Main Mobile Net',
          code: 'main_net',
          iconAsset: '',
          category: VtuCategory.data,
        ),
      ]);
      VtuService.setPackages(
        category: VtuCategory.data,
        providerCode: 'main_net',
        packages: [
          VtuPackage(
            planId: 'plan_1',
            name: 'Main 2GB Monthly',
            price: 1200,
            validity: '30 Days',
          ),
        ],
      );

      final service = BankingService()
        ..setScheduledBills([
          const ScheduledBillItem(
            id: 'sb_1',
            title: 'Home Power Meter',
            dueText: 'Auto debit on 1st of month',
            amount: 10000,
            category: 'electricity',
          ),
        ])
        ..setBillHistory([
          BillHistoryItem(
            id: 'bh_1',
            title: 'Main Mobile Recharge',
            subtitle: '28 Nov 2026',
            amount: 1200,
            category: 'data',
            timestamp: DateTime(2026, 11, 28),
          ),
        ]);

      await tester.pumpWidget(_wrapWithBanking(const BillsScreen(), service: service));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Home Power Meter'), findsOneWidget);
      expect(find.text('Main Mobile Recharge'), findsOneWidget);
      expect(find.text('View All'), findsOneWidget);

      await tester.ensureVisible(find.text('Data').first);
      await tester.tap(find.text('Data').first);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Main Mobile Net'), findsOneWidget);
      expect(find.text('Main 2GB Monthly'), findsOneWidget);
      expect(find.text('Pay ₦1,200'), findsOneWidget);
    });

    testWidgets('renders circular VtuBrandLogo across networks, TV, power, input, packages, scheduled, and recent', (tester) async {
      VtuService.setProviders(VtuCategory.airtime, [
        VtuProvider(id: 'mtn', name: 'MTN', code: 'mtn', iconAsset: '', category: VtuCategory.airtime),
        VtuProvider(id: 'airtel', name: 'Airtel', code: 'airtel', iconAsset: '', category: VtuCategory.airtime),
        VtuProvider(id: 'glo', name: 'Glo', code: 'glo', iconAsset: '', category: VtuCategory.airtime),
        VtuProvider(id: '9mobile', name: '9mobile', code: '9mobile', iconAsset: '', category: VtuCategory.airtime),
      ]);
      VtuService.setProviders(VtuCategory.data, [
        VtuProvider(id: 'mtn', name: 'MTN', code: 'mtn', iconAsset: '', category: VtuCategory.data),
      ]);
      VtuService.setPackages(
        category: VtuCategory.data,
        providerCode: 'mtn',
        packages: [
          VtuPackage(planId: 'd1', name: '1.5GB Monthly', price: 1500, validity: '30 Days'),
        ],
      );
      VtuService.setProviders(VtuCategory.cableTv, [
        VtuProvider(id: 'dstv', name: 'DStv', code: 'dstv', iconAsset: '', category: VtuCategory.cableTv),
        VtuProvider(id: 'gotv', name: 'GOtv', code: 'gotv', iconAsset: '', category: VtuCategory.cableTv),
        VtuProvider(id: 'startimes', name: 'StarTimes', code: 'startimes', iconAsset: '', category: VtuCategory.cableTv),
        VtuProvider(id: 'showmax', name: 'Showmax', code: 'showmax', iconAsset: '', category: VtuCategory.cableTv),
      ]);
      VtuService.setProviders(VtuCategory.electricity, [
        VtuProvider(id: 'ikedc', name: 'Ikeja Electric', code: 'ikedc', iconAsset: '', category: VtuCategory.electricity),
      ]);

      final service = BankingService()
        ..setScheduledBills([
          const ScheduledBillItem(
            id: 'sb_1',
            title: 'Ikeja Electric Prepaid',
            dueText: 'Monthly Auto Pay',
            amount: 15000,
            category: 'electricity',
          ),
        ])
        ..setBillHistory([
          BillHistoryItem(
            id: 'bh_1',
            title: 'MTN Airtime',
            subtitle: '08030000000',
            amount: 1000,
            category: 'airtime',
            timestamp: DateTime(2026, 11, 28),
          ),
        ]);

      await tester.pumpWidget(_wrapWithBanking(const BillsScreen(), service: service));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(VtuBrandLogo), findsWidgets);

      final circularContainers = find.descendant(
        of: find.byType(VtuBrandLogo),
        matching: find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.decoration is BoxDecoration &&
              (w.decoration! as BoxDecoration).shape == BoxShape.circle,
        ),
      );
      expect(circularContainers, findsWidgets);

      // Verify all categories render circular brand logos without exceptions
      await tester.tap(find.text('Data').first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('1.5GB Monthly'), findsOneWidget);

      await tester.tap(find.text('Electricity').first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Ikeja Electric'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(VtuBrandLogo),
          matching: find.byType(Image),
        ),
        findsWidgets,
      );

      await tester.tap(find.text('Cable TV').first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('DStv'), findsWidgets);
    });

    test('resolves all 12 Nigerian DisCos accurately and maps bundled PNG asset paths', () {
      final cases = <({String code, String name, VtuBrandIdentity expected})>[
        (code: 'ikedc', name: 'Ikeja Electric', expected: VtuBrandIdentity.ikedc),
        (code: 'ekedp', name: 'Eko Electricity Distribution', expected: VtuBrandIdentity.ekedc),
        (code: 'aedc', name: 'Abuja Electric', expected: VtuBrandIdentity.aedc),
        (code: 'ibedc', name: 'Ibadan Electricity', expected: VtuBrandIdentity.ibedc),
        (code: 'eedc', name: 'Enugu Electric', expected: VtuBrandIdentity.eedc),
        (code: 'port-harcourt-electric', name: 'Port Harcourt Electricity', expected: VtuBrandIdentity.phed),
        (code: 'kedco', name: 'Kano Electric', expected: VtuBrandIdentity.kedco),
        (code: 'kaedco', name: 'Kaduna Electric', expected: VtuBrandIdentity.kaedco),
        (code: 'jedplc', name: 'Jos Electric', expected: VtuBrandIdentity.jed),
        (code: 'bedc', name: 'Benin Electricity', expected: VtuBrandIdentity.bedc),
        (code: 'yola-electric', name: 'Yola Electricity', expected: VtuBrandIdentity.yedc),
        (code: 'aple', name: 'Aba Electric Payment', expected: VtuBrandIdentity.abaPower),
      ];

      for (final item in cases) {
        final resolved = VtuBrandLogo.resolveBrand(code: item.code, name: item.name);
        expect(resolved, item.expected, reason: 'Failed resolving ${item.code}');
        expect(
          VtuBrandLogo.discoAssetPath(resolved),
          isNotNull,
          reason: 'Missing DisCo asset path for ${item.expected}',
        );
      }
    });

    test('detectNigerianNetworkSlug identifies MTN, Airtel, Glo, 9mobile across formats', () {
      expect(VtuService.detectNigerianNetworkSlug('08031234567'), 'mtn');
      expect(VtuService.detectNigerianNetworkSlug('+2348061234567'), 'mtn');
      expect(VtuService.detectNigerianNetworkSlug('07025123456'), 'mtn');
      expect(VtuService.detectNigerianNetworkSlug('09161234567'), 'mtn');
      expect(VtuService.detectNigerianNetworkSlug('8131234567'), 'mtn');

      expect(VtuService.detectNigerianNetworkSlug('08021234567'), 'airtel');
      expect(VtuService.detectNigerianNetworkSlug('+234 901 234 5678'), 'airtel');
      expect(VtuService.detectNigerianNetworkSlug('09111234567'), 'airtel');

      expect(VtuService.detectNigerianNetworkSlug('08051234567'), 'glo');
      expect(VtuService.detectNigerianNetworkSlug('07051234567'), 'glo');
      expect(VtuService.detectNigerianNetworkSlug('09151234567'), 'glo');

      expect(VtuService.detectNigerianNetworkSlug('08091234567'), '9mobile');
      expect(VtuService.detectNigerianNetworkSlug('08171234567'), '9mobile');
      expect(VtuService.detectNigerianNetworkSlug('09091234567'), '9mobile');

      expect(VtuService.detectNigerianNetworkSlug('080'), isNull);
      expect(VtuService.detectNigerianNetworkSlug('01999999999'), isNull);
    });

    testWidgets('automatically detects network provider when typing phone number and allows manual override for ported numbers', (tester) async {
      VtuService.setProviders(VtuCategory.data, [
        VtuProvider(id: 'mtn', name: 'MTN', code: 'mtn', iconAsset: '', category: VtuCategory.data),
        VtuProvider(id: 'airtel', name: 'Airtel', code: 'airtel', iconAsset: '', category: VtuCategory.data),
        VtuProvider(id: 'glo', name: 'Glo', code: 'glo', iconAsset: '', category: VtuCategory.data),
      ]);
      VtuService.setPackages(
        category: VtuCategory.data,
        providerCode: 'mtn',
        packages: [
          VtuPackage(planId: 'm1', name: 'MTN 1GB Monthly', price: 1000, validity: '30 Days'),
        ],
      );
      VtuService.setPackages(
        category: VtuCategory.data,
        providerCode: 'airtel',
        packages: [
          VtuPackage(planId: 'a1', name: 'Airtel 2GB Monthly', price: 1500, validity: '30 Days'),
        ],
      );
      VtuService.setPackages(
        category: VtuCategory.data,
        providerCode: 'glo',
        packages: [
          VtuPackage(planId: 'g1', name: 'Glo 3GB Monthly', price: 1200, validity: '30 Days'),
        ],
      );

      await tester.pumpWidget(
        _wrapWithBanking(const BillsScreen(initialCategory: VtuCategory.data)),
      );
      await tester.pumpAndSettle();

      expect(find.text('MTN 1GB Monthly'), findsOneWidget);
      final phoneField = find.widgetWithText(TextField, '0801 234 5678');

      await tester.enterText(phoneField, '08021234567');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Detected: Airtel'), findsOneWidget);
      expect(find.text('Airtel 2GB Monthly'), findsOneWidget);
      expect(find.text('Pay ₦1,500'), findsOneWidget);

      await tester.enterText(phoneField, '08051234567');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Detected: Glo'), findsOneWidget);
      expect(find.text('Glo 3GB Monthly'), findsOneWidget);
      expect(find.text('Pay ₦1,200'), findsOneWidget);

      // Manual override for ported number stays sticky while editing trailing digits
      await tester.ensureVisible(find.text('MTN').first);
      await tester.tap(find.text('MTN').first);
      await tester.pumpAndSettle();
      expect(find.text('MTN 1GB Monthly'), findsOneWidget);
      expect(find.text('Pay ₦1,000'), findsOneWidget);

      await tester.enterText(phoneField, '08051234568');
      await tester.pumpAndSettle();
      expect(find.text('MTN 1GB Monthly'), findsOneWidget);
      expect(find.text('Pay ₦1,000'), findsOneWidget);
    });
  });

  group('VTU.ng VtuService adapter', () {
    test('populates data providers from catalog, retries 429, and falls back on 403 invalid_scope', () async {
      VtuService.configureVtuForDebug(
        secretKey: 'vtu_sk_test_mock_key',
        publicKey: 'vtu_pk_test_mock_key',
        baseUrl: 'https://sandbox.vtu.ng/v1',
      );
      var planAttempts = 0;
      var catalogCalls = 0;

      VtuService.httpClient = MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer vtu_sk_test_mock_key');
        if (request.url.path.endsWith('/bills/catalog')) {
          catalogCalls++;
          final type = request.url.queryParameters['type'];
          if (type == 'data') {
            return http.Response(
              jsonEncode({
                'data': [
                  {
                    'type': 'data',
                    'name': 'Data',
                    'providers': [
                      {'slug': 'mtn', 'name': 'MTN Nigeria', 'label': 'MTN'},
                      {'slug': 't2mobile', 'name': 'T2mobile Nigeria', 'label': 'T2mobile'},
                    ],
                  },
                ],
              }),
              200,
            );
          }
          if (type == 'airtime') {
            return http.Response(
              jsonEncode({
                'error': {
                  'code': 'invalid_scope',
                  'message': 'This API key does not have bills:read.',
                },
              }),
              403,
            );
          }
        }
        if (request.url.path.endsWith('/bills/data-plans')) {
          planAttempts++;
          if (planAttempts == 1) {
            return http.Response(
              jsonEncode({'message': 'Too many requests'}),
              429,
            );
          }
          expect(request.url.queryParameters['network'], 'mtn');
          return http.Response(
            jsonEncode({
              'data': [
                {
                  'variation_code': 'sbx_mtn-1gb-350',
                  'name': 'MTN 1GB Daily',
                  'amount': 500,
                  'fixed_price': true,
                },
              ],
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/bills/cable-packages')) {
          expect(request.url.queryParameters['provider'], 'dstv');
          return http.Response(
            jsonEncode({
              'data': [
                {
                  'variation_code': 'sbx_dstv-compact',
                  'name': 'DStv Compact',
                  'amount': 15700,
                  'fixed_price': true,
                },
              ],
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final dataProviders = await VtuService.fetchProviders(VtuCategory.data);
      expect(catalogCalls, 1);
      expect(dataProviders.length, 2);
      expect(dataProviders.first.code, 'mtn');
      expect(dataProviders.last.code, 't2mobile');

      final airtimeProviders = await VtuService.fetchProviders(VtuCategory.airtime);
      expect(airtimeProviders.map((p) => p.code), ['mtn', 'glo', 'airtel', 't2mobile']);

      final dataPlans = await VtuService.fetchPackages(
        category: VtuCategory.data,
        providerCode: 'mtn',
      );
      expect(planAttempts, 2); // 1st hit 429, retried cleanly
      expect(dataPlans.length, 1);
      expect(dataPlans.first.planId, 'sbx_mtn-1gb-350');
      expect(dataPlans.first.name, 'MTN 1GB Daily');
      expect(dataPlans.first.price, 500);

      final cablePlans = await VtuService.fetchPackages(
        category: VtuCategory.cableTv,
        providerCode: 'dstv',
      );
      expect(cablePlans.length, 1);
      expect(cablePlans.first.planId, 'sbx_dstv-compact');
      expect(cablePlans.first.name, 'DStv Compact');
    });

    test('validates electricity and cable accounts and extracts electricity_token on purchase', () async {
      VtuService.configureVtuForDebug(
        secretKey: 'vtu_sk_test_mock_key',
        publicKey: 'vtu_pk_test_mock_key',
        baseUrl: 'https://sandbox.vtu.ng/v1',
      );
      VtuService.httpClient = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (request.url.path.endsWith('/bills/electricity/verify-meter')) {
          expect(body['disco_slug'], 'ikedc');
          expect(body['meter_number'], '12345671234');
          expect(body['meter_type'], 'prepaid');
          return http.Response(
            jsonEncode({
              'message': 'Meter verified successfully.',
              'verification': {'customer_name': 'JANE DOE', 'meter_type': 'prepaid'},
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/bills/cable-tv/verify-smartcard')) {
          expect(body['provider'], 'dstv');
          expect(body['smartcard_number'], '10001234');
          return http.Response(
            jsonEncode({
              'message': 'Smartcard verified successfully.',
              'verification': {'customer_name': 'JOHN DOE'},
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/bills/electricity')) {
          expect(request.headers['Idempotency-Key'], isNotEmpty);
          expect(body['disco_slug'], 'ikedc');
          expect(body['meter_type'], 'prepaid');
          expect(body['amount'], 5000);
          return http.Response(
            jsonEncode({
              'message': 'Your electricity token has been generated.',
              'transaction': {
                'reference': 'SBX_REF_12345',
                'status': {'value': 'completed', 'is_final': true},
                'metadata': {
                  'electricity_token': '4521-8932-1209-7743',
                },
              },
            }),
            201,
          );
        }
        return http.Response('Not found', 404);
      });

      final meterCheck = await VtuService.validateCustomerAccount(
        serviceCode: 'ikedc',
        accountNumber: '12345671234',
        type: 'prepaid',
      );
      expect(meterCheck.isValid, isTrue);
      expect(meterCheck.customerName, 'JANE DOE');

      final cableCheck = await VtuService.validateCustomerAccount(
        serviceCode: 'dstv',
        accountNumber: '10001234',
        type: 'smartcard',
      );
      expect(cableCheck.isValid, isTrue);
      expect(cableCheck.customerName, 'JOHN DOE');

      final purchase = await VtuService.payElectricityBill(
        discoCode: 'ikedc',
        meterNumber: '12345671234',
        meterType: 'prepaid',
        amount: 5000,
        customerPhone: '+2348000000000',
      );
      expect(purchase.success, isTrue);
      expect(purchase.reference, 'SBX_REF_12345');
      expect(purchase.token, '4521-8932-1209-7743');
    });

    test('VtuProvider.fromJson extracts logo, logo_url, and image fields into iconAsset', () {
      final fromLogo = VtuProvider.fromJson({
        'name': 'MTN Nigeria',
        'slug': 'mtn',
        'logo': 'https://cdn.example.com/mtn.png',
      });
      final fromLogoUrl = VtuProvider.fromJson({
        'name': 'Airtel Nigeria',
        'slug': 'airtel',
        'logo_url': 'https://cdn.example.com/airtel.png',
      });
      final fromImage = VtuProvider.fromJson({
        'name': 'DStv',
        'slug': 'dstv',
        'image': 'https://cdn.example.com/dstv.png',
      });

      expect(fromLogo.iconAsset, 'https://cdn.example.com/mtn.png');
      expect(fromLogoUrl.iconAsset, 'https://cdn.example.com/airtel.png');
      expect(fromImage.iconAsset, 'https://cdn.example.com/dstv.png');
    });

    testWidgets('renders Electricity Verify button cleanly under AppTheme on narrow cover width', (tester) async {
      await tester.binding.setSurfaceSize(const Size(344, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      VtuService.setProviders(VtuCategory.electricity, [
        VtuProvider(id: 'ikedc', name: 'Ikeja Electric', code: 'ikedc', iconAsset: '', category: VtuCategory.electricity),
      ]);

      await tester.pumpWidget(
        _wrapWithBanking(
          const BillsScreen(initialCategory: VtuCategory.electricity),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Verify'), findsOneWidget);
      expect(find.text('Pay Now'), findsOneWidget);
    });
  });
}
