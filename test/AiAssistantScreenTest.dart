import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:tranzfa_bank/screens/AiAssistantScreen.dart';
import 'package:tranzfa_bank/services/AiAttachmentBridge.dart';
import 'package:tranzfa_bank/services/AiService.dart';
import 'package:tranzfa_bank/services/AiVoiceBridge.dart';
import 'package:tranzfa_bank/services/ApiService.dart';
import 'package:tranzfa_bank/services/BankingService.dart';
import 'package:tranzfa_bank/theme/AppTheme.dart';

class _FakeVoiceRecorder implements AiVoiceRecorder {
  bool permissionGranted = true;
  bool started = false;
  bool cancelled = false;
  Uint8List nextBytes = Uint8List.fromList([1, 2, 3, 4, 5]);

  @override
  Future<bool> hasPermission() async => permissionGranted;

  @override
  Future<void> startRecording() async {
    started = true;
    cancelled = false;
  }

  @override
  Future<Uint8List?> stopRecording() async {
    started = false;
    return nextBytes;
  }

  @override
  Future<void> cancelRecording() async {
    started = false;
    cancelled = true;
  }

  @override
  void dispose() {}
}

class _FakeVoicePlayer implements AiVoicePlayer {
  final StreamController<bool> _ctrl = StreamController<bool>.broadcast();
  int playCount = 0;
  Uint8List? lastBytes;

  @override
  Stream<bool> get playingStream => _ctrl.stream;

  @override
  Future<void> playBytes(Uint8List bytes, {String? mimeType}) async {
    playCount++;
    lastBytes = bytes;
    _ctrl.add(true);
  }

  @override
  Future<void> pause() async {
    _ctrl.add(false);
  }

  @override
  Future<void> stop() async {
    _ctrl.add(false);
  }

  @override
  void dispose() {
    _ctrl.close();
  }
}

class _FakeAttachmentPicker implements AiAttachmentPicker {
  AiChatAttachment? nextGalleryImage;
  AiChatAttachment? nextCameraPhoto;
  List<AiChatAttachment> nextDocs = const [];

  @override
  Future<AiChatAttachment?> pickImageFromGallery() async => nextGalleryImage;

  @override
  Future<AiChatAttachment?> capturePhoto() async => nextCameraPhoto;

  @override
  Future<List<AiChatAttachment>> pickDocuments() async => nextDocs;
}

Widget _wrapWithBanking(Widget child, {BankingService? service}) {
  return ChangeNotifierProvider<BankingService>(
    create: (_) => service ?? BankingService(),
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.light,
      home: child,
    ),
  );
}

void main() {
  setUp(() {
    AiService.resetDebugState();
    ApiService.clearSession();
  });

  tearDown(() {
    AiService.resetDebugState();
    ApiService.clearSession();
  });

  group('AiAssistantScreen and AiService', () {
    testWidgets(
      'shows live Naira snapshot card with no fake USD mockups or GPT/Yield/Loan labels',
      (tester) async {
        final bank = BankingService();
        bank.login('Sarah Okonjo', 'sarah@tranzfa.test');
        bank.applyServerProfile({
          'customerId': 'cust1',
          'firstName': 'Sarah',
          'fullName': 'Sarah Okonjo',
          'email': 'sarah@tranzfa.test',
          'kycTier': 'TIER_2',
          'primaryAccountBalance': 150000.0,
        });

        await tester.pumpWidget(
          _wrapWithBanking(
            AiAssistantScreen(
              voiceRecorder: _FakeVoiceRecorder(),
              voicePlayer: _FakeVoicePlayer(),
            ),
            service: bank,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Tranzfa AI'), findsOneWidget);
        expect(find.text('FINANCIAL COACH · SMART ASSISTANT'), findsOneWidget);
        expect(find.text('Set Privacy'), findsOneWidget);
        expect(find.text('Your NGN wallet is ready'), findsOneWidget);
        expect(find.text('₦150,000.00'), findsOneWidget);
        expect(find.byKey(const Key('aiVoiceMicBtn')), findsOneWidget);
        expect(find.textContaining('GPT'), findsNothing);
        expect(find.textContaining('gpt'), findsNothing);
        expect(find.textContaining('Yield'), findsNothing);
        expect(find.textContaining('Loan'), findsNothing);
        expect(find.textContaining('powered by'), findsNothing);
        expect(find.textContaining('\$240.00'), findsNothing);
        expect(find.textContaining('\$42.50'), findsNothing);
      },
    );

    testWidgets(
      'Chat only mode strips markdown asterisks, redacts secrets, and omits snapshot',
      (tester) async {
        final capturedBodies = <Map<String, dynamic>>[];
        String? capturedAuthHeader;

        AiService.configureOpenAiForDebug(
          apiKey: 'sk-test-debug-secret-9999',
          model: 'gpt-4.1-mini',
          baseUrl: 'https://api.openai.com/v1',
        );
        AiService.httpClient = MockClient((request) async {
          expect(
            request.url.toString(),
            'https://api.openai.com/v1/responses',
          );
          capturedAuthHeader = request.headers['Authorization'];
          capturedBodies.add(jsonDecode(request.body) as Map<String, dynamic>);
          return http.Response(
            jsonEncode({
              'output': [
                {
                  'content': [
                    {
                      'type': 'output_text',
                      'text':
                          '**Budget Plan**\n* Save 20% first\n* Keep *emergency* cash ready',
                    }
                  ]
                }
              ]
            }),
            200,
          );
        });

        final bank = BankingService();
        bank.login('Demo User', 'demo@tranzfa.test');
        bank.applyServerProfile({
          'customerId': 'demo001',
          'firstName': 'Demo',
          'fullName': 'Demo User',
          'kycTier': 'TIER_2',
          'primaryAccountBalance': 250000.0,
          'primaryAccountNumber': '2048591823',
        });

        await tester.pumpWidget(
          _wrapWithBanking(
            AiAssistantScreen(
              voiceRecorder: _FakeVoiceRecorder(),
              voicePlayer: _FakeVoicePlayer(),
            ),
            service: bank,
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byType(TextField),
          'My pin: 4321 and account 2048591823 help me budget',
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('aiTextSendBtn')));
        await tester.pumpAndSettle();

        expect(find.text('Choose what Tranzfa AI can use'), findsOneWidget);
        expect(find.textContaining('GPT'), findsNothing);
        expect(find.textContaining('gpt'), findsNothing);
        await tester.tap(find.text('Chat only'));
        await tester.pumpAndSettle();

        expect(capturedAuthHeader, 'Bearer sk-test-debug-secret-9999');
        expect(capturedBodies, hasLength(1));
        final payload = capturedBodies.first;
        final instructions = payload['instructions'] as String;
        expect(instructions, isNot(contains('250,000.00')));
        expect(instructions, isNot(contains('2048591823')));

        final sentText = jsonEncode(payload['input']);
        expect(sentText, contains('pin: [REDACTED]'));
        expect(sentText, contains('[REDACTED NUMBER]'));
        expect(sentText, isNot(contains('4321')));
        expect(sentText, isNot(contains('2048591823')));

        expect(find.text('Chat Only'), findsOneWidget);
        expect(find.textContaining('*'), findsNothing);
        expect(
          find.text('Budget Plan\n• Save 20% first\n• Keep emergency cash ready'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Voice note records, transcribes, strips asterisks, speaks reply, and plays audio',
      (tester) async {
        final recorder = _FakeVoiceRecorder();
        final player = _FakeVoicePlayer();
        final urlsCalled = <String>[];
        const utf8Headers = {'content-type': 'application/json; charset=utf-8'};

        AiService.configureOpenAiForDebug(
          apiKey: 'sk-voice-test-1234',
          model: 'gpt-4.1-mini',
          baseUrl: 'https://api.openai.com/v1',
        );
        AiService.httpClient = MockClient((request) async {
          urlsCalled.add(request.url.path);
          if (request.url.path.endsWith('/audio/transcriptions')) {
            return http.Response(
              jsonEncode({'text': 'How much can I spend daily in Naira?'}),
              200,
              headers: utf8Headers,
            );
          }
          if (request.url.path.endsWith('/responses')) {
            return http.Response(
              jsonEncode({
                'output': [
                  {
                    'content': [
                      {
                        'type': 'output_text',
                        'text':
                            '**Daily Guide**: Keep utility bills under *20%* of inflow.',
                      }
                    ]
                  }
                ]
              }),
              200,
              headers: utf8Headers,
            );
          }
          if (request.url.path.endsWith('/audio/speech')) {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['input'], isNot(contains('*')));
            return http.Response.bytes([73, 68, 51, 99, 100], 200);
          }
          return http.Response('Not found', 404);
        });

        await tester.pumpWidget(
          _wrapWithBanking(
            AiAssistantScreen(
              voiceRecorder: recorder,
              voicePlayer: player,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('aiVoiceMicBtn')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Chat only'));
        await tester.pumpAndSettle();

        expect(recorder.started, isTrue);
        expect(find.textContaining('Recording voice note'), findsOneWidget);

        await tester.tap(find.byKey(const Key('aiVoiceSendBtn')));
        await tester.pumpAndSettle();

        expect(recorder.started, isFalse);
        expect(
          urlsCalled,
          containsAll([
            '/v1/audio/transcriptions',
            '/v1/responses',
            '/v1/audio/speech',
          ]),
        );
        expect(
          find.text('How much can I spend daily in Naira?'),
          findsOneWidget,
        );
        expect(
          find.text('Daily Guide: Keep utility bills under 20% of inflow.'),
          findsOneWidget,
        );
        expect(find.textContaining('*'), findsNothing);
        expect(find.textContaining('Voice note'), findsWidgets);
        expect(player.playCount, 1);
        expect(player.lastBytes, Uint8List.fromList([73, 68, 51, 99, 100]));
      },
    );

    testWidgets(
      'Share account data includes anonymized Naira balances and bills and updates insight',
      (tester) async {
        final capturedInstructions = <String>[];
        var callCount = 0;

        AiService.configureOpenAiForDebug(
          apiKey: 'sk-test-debug-key-1234',
          model: 'gpt-4.1-mini',
        );
        AiService.httpClient = MockClient((request) async {
          callCount++;
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          capturedInstructions.add(body['instructions'] as String);

          final inputJson = jsonEncode(body['input']);
          const utf8Headers = {'content-type': 'application/json; charset=utf-8'};
          if (inputJson.contains('Generate ONE JSON object')) {
            return http.Response(
              jsonEncode({
                'output': [
                  {
                    'content': [
                      {
                        'type': 'output_text',
                        'text': jsonEncode({
                          'badge': 'BILL WATCH',
                          'headline': '**Electricity** tops recent bill spend',
                          'highlightValue': '₦12,500',
                          'summary':
                              'You paid *₦12,500* on utilities while keeping ₦240,000 ready.',
                          'recommendation':
                              'Track monthly power tokens inside Bills.',
                          'actionRoute': 'bills',
                        }),
                      }
                    ]
                  }
                ]
              }),
              200,
              headers: utf8Headers,
            );
          }

          return http.Response(
            jsonEncode({
              'output': [
                {
                  'content': [
                    {
                      'type': 'output_text',
                      'text':
                          'With ₦240,000 left after bills, save ₦40,000 monthly in Tranzfa Grow.',
                    }
                  ]
                }
              ]
            }),
            200,
            headers: utf8Headers,
          );
        });

        final bank = BankingService();
        bank.login('Sarah Okonjo', 'sarah@tranzfa.test');
        bank.applyServerProfile({
          'customerId': 'cust2',
          'firstName': 'Sarah',
          'fullName': 'Sarah Okonjo',
          'kycTier': 'TIER_2',
          'primaryAccountBalance': 252500.0,
          'primaryAccountNumber': '0123456789',
        });
        bank.recordBillPayment(
          id: 'bill1',
          title: 'IKEDC Prepaid • 45019283741',
          subtitle: '08031234567',
          amount: 12500,
          category: 'Electricity',
        );

        await tester.pumpWidget(
          _wrapWithBanking(
            AiAssistantScreen(
              voiceRecorder: _FakeVoiceRecorder(),
              voicePlayer: _FakeVoicePlayer(),
            ),
            service: bank,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Set Privacy'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Share account data'));
        await tester.pumpAndSettle();

        expect(find.text('Snapshot On'), findsOneWidget);
        expect(find.text('Electricity tops recent bill spend'), findsOneWidget);
        expect(find.textContaining('*'), findsNothing);

        await tester.enterText(find.byType(TextField), 'Analyze my balance');
        await tester.pump();
        await tester.tap(find.byKey(const Key('aiTextSendBtn')));
        await tester.pumpAndSettle();

        expect(callCount, greaterThanOrEqualTo(2));
        expect(capturedInstructions.last, contains('240,000.00'));
        expect(capturedInstructions.last, contains('Electricity'));
        expect(capturedInstructions.last, contains('spendSummary'));
        expect(capturedInstructions.last, isNot(contains('0123456789')));
        expect(capturedInstructions.last, isNot(contains('45019283741')));
        expect(
          find.text(
            'With ₦240,000 left after bills, save ₦40,000 monthly in Tranzfa Grow.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'surfaces safe AI HTTP 401 diagnostic without leaking API key',
      (tester) async {
        AiService.configureOpenAiForDebug(
          apiKey: 'sk-secret-key-should-not-appear',
        );
        AiService.httpClient = MockClient((_) async {
          return http.Response('{"error":{"message":"Incorrect API key"}}', 401);
        });

        final bank = BankingService();
        await tester.pumpWidget(
          _wrapWithBanking(
            AiAssistantScreen(
              voiceRecorder: _FakeVoiceRecorder(),
              voicePlayer: _FakeVoicePlayer(),
            ),
            service: bank,
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), 'Hello AI');
        await tester.pump();
        await tester.tap(find.byKey(const Key('aiTextSendBtn')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Chat only'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('AI service authentication failed'),
          findsOneWidget,
        );
        expect(
          find.textContaining('sk-secret-key-should-not-appear'),
          findsNothing,
        );
      },
    );

    test(
      'buildLocalSnapshotInsight shows live Naira activity without fake food text',
      () {
        final bank = BankingService();
        bank.login('Sarah Okonjo', 'sarah@tranzfa.test');
        bank.applyServerProfile({
          'customerId': 'cust3',
          'firstName': 'Sarah',
          'fullName': 'Sarah Okonjo',
          'kycTier': 'TIER_2',
          'primaryAccountBalance': 185000.0,
        });

        final insight = AiService.buildLocalSnapshotInsight(bank);
        final snapshot = AiService.buildAccountSnapshot(bank);

        expect(insight.badge, 'WALLET PULSE');
        expect(insight.headline, 'Your NGN wallet is ready');
        expect(insight.highlightValue, '₦185,000.00');
        expect(insight.summary, isNot(contains('on food this week')));
        expect(snapshot.containsKey('spendSummary'), isTrue);
        expect(snapshot.containsKey('savingsSummary'), isTrue);
        expect(snapshot.containsKey('growSummary'), isFalse);
        expect(snapshot.containsKey('yieldSummary'), isFalse);
      },
    );

    testWidgets(
      'Analyze button calls OpenAI analysis endpoint with savings and wallet snapshot when consented',
      (tester) async {
        AiService.configureOpenAiForDebug(
          apiKey: 'sk-proj-analysis-test-0001',
          model: 'gpt-4.1-mini',
        );
        AiService.httpClient = MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer sk-proj-analysis-test-0001');
          return http.Response(
            jsonEncode({
              'output': [
                {
                  'content': [
                    {
                      'type': 'output_text',
                      'text': jsonEncode({
                        'badge': 'AI ANALYSIS',
                        'headline': 'Strong SafeLock savings momentum',
                        'highlightValue': '₦165,000',
                        'summary': 'You hold ₦165,000 across SafeLock and Target savings alongside ₦250,000 wallet liquidity.',
                        'recommendation': 'Automate weekly SafeLock top ups after salary credit.',
                        'actionRoute': 'transactions',
                      }),
                    },
                  ],
                },
              ],
            }),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final bank = BankingService()..login('Demo User', 'demo@tranzfa.test');

        await tester.pumpWidget(
          _wrapWithBanking(
            AiAssistantScreen(
              voiceRecorder: _FakeVoiceRecorder(),
              voicePlayer: _FakeVoicePlayer(),
            ),
            service: bank,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('aiRefreshAnalysisBtn')));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Share account data'));
        await tester.pumpAndSettle();

        expect(find.text('AI ANALYSIS'), findsOneWidget);
        expect(find.text('Strong SafeLock savings momentum'), findsOneWidget);
      },
    );

    testWidgets(
      'attaches image and PDF document, previews them, and sends multimodal payload',
      (tester) async {
        final png1x1 = base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
        );
        final picker = _FakeAttachmentPicker()
          ..nextGalleryImage = AiChatAttachment(
            name: 'transferReceipt.png',
            mimeType: 'image/png',
            bytes: png1x1,
          )
          ..nextDocs = [
            AiChatAttachment(
              name: 'bankStatement.pdf',
              mimeType: 'application/pdf',
              bytes: Uint8List.fromList(utf8.encode('%PDF-1.4\nStatement 5000 NGN')),
            ),
          ];

        Map<String, dynamic>? capturedPayload;
        AiService.configureOpenAiForDebug(
          apiKey: 'sk-attach-test-1234',
          model: 'gpt-4.1-mini',
        );
        AiService.httpClient = MockClient((request) async {
          capturedPayload = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'output': [
                {
                  'content': [
                    {
                      'type': 'output_text',
                      'text':
                          '**Summary**: Both your receipt image and statement PDF look valid.',
                    }
                  ]
                }
              ]
            }),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        });

        await tester.pumpWidget(
          _wrapWithBanking(
            AiAssistantScreen(
              voiceRecorder: _FakeVoiceRecorder(),
              voicePlayer: _FakeVoicePlayer(),
              attachmentPicker: picker,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('aiAttachBtn')));
        await tester.pumpAndSettle();
        expect(find.text('Attach image or document'), findsOneWidget);
        await tester.tap(find.byKey(const Key('attachGalleryOpt')));
        await tester.pumpAndSettle();

        expect(find.text('transferReceipt.png'), findsOneWidget);

        await tester.tap(find.byKey(const Key('aiAttachBtn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('attachDocsOpt')));
        await tester.pumpAndSettle();

        expect(find.textContaining('bankStatement.pdf'), findsOneWidget);
        expect(find.byKey(const Key('aiTextSendBtn')), findsOneWidget);

        await tester.tap(find.byKey(const Key('aiTextSendBtn')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Chat only'));
        await tester.pumpAndSettle();

        final sentContent = (capturedPayload!['input'] as List).last['content'] as List;
        expect(sentContent.any((p) => p['type'] == 'input_image'), isTrue);
        expect(
          sentContent.any(
            (p) =>
                p['type'] == 'input_file' &&
                p['filename'] == 'bankStatement.pdf',
          ),
          isTrue,
        );
        expect(
          find.text('Summary: Both your receipt image and statement PDF look valid.'),
          findsOneWidget,
        );
        expect(find.textContaining('*'), findsNothing);
      },
    );
  });
}
