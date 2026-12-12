import 'dart:convert';
import 'package:http/http.dart' as http;
import 'ApiService.dart';
import 'SecurityService.dart';

class BankInfo {
  final String code;
  final String name;
  final String logoEmoji;
  final String nibssCode;

  BankInfo({
    required this.code,
    required this.name,
    required this.logoEmoji,
    required this.nibssCode,
  });
}

class AccountResolutionResult {
  final bool success;
  final String accountNumber;
  final String accountName;
  final String bankName;
  final String bankCode;
  final String? bvnMasked;
  final String? errorMessage;

  AccountResolutionResult({
    required this.success,
    required this.accountNumber,
    required this.accountName,
    required this.bankName,
    required this.bankCode,
    this.bvnMasked,
    this.errorMessage,
  });
}

class TransferExecutionResult {
  final bool success;
  final String reference;
  final String sessionId;
  final double amount;
  final double fee;
  final String recipientName;
  final String bankName;
  final String accountNumber;
  final String status;
  final String message;
  final DateTime timestamp;

  TransferExecutionResult({
    required this.success,
    required this.reference,
    required this.sessionId,
    required this.amount,
    required this.fee,
    required this.recipientName,
    required this.bankName,
    required this.accountNumber,
    required this.status,
    required this.message,
    required this.timestamp,
  });
}

class VirtualAccountResult {
  final bool success;
  final String accountNumber;
  final String bankName;
  final String bankCode;
  final String accountName;
  final String routingCode;
  final String message;

  VirtualAccountResult({
    required this.success,
    required this.accountNumber,
    required this.bankName,
    required this.bankCode,
    required this.accountName,
    required this.routingCode,
    required this.message,
  });
}

class KycVerificationResult {
  final bool success;
  final int tierLevel;
  final String verifiedName;
  final String bvnMasked;
  final double dailyTransferLimit;
  final String message;

  KycVerificationResult({
    required this.success,
    required this.tierLevel,
    required this.verifiedName,
    required this.bvnMasked,
    required this.dailyTransferLimit,
    required this.message,
  });
}

class CoreBankingService {
  static String get baseUrl => ApiService.baseUrl;
  static String? _apiToken;

  static String? get _effectiveToken {
    final override = _apiToken?.trim();
    if (override != null && override.isNotEmpty) return override;
    final apiJwt = ApiService.jwtToken?.trim();
    return (apiJwt != null && apiJwt.isNotEmpty) ? apiJwt : null;
  }

  static void setAuthToken(String token) {
    _apiToken = token;
  }

  // 1. List Licensed Commercial & Fintech Banks in Nigeria
  static List<BankInfo> getCommercialBanks() {
    return [
      BankInfo(code: '058', name: 'Guaranty Trust Bank (GTBank)', logoEmoji: '🟧', nibssCode: '000013'),
      BankInfo(code: '044', name: 'Access Bank Nigeria', logoEmoji: '🟦', nibssCode: '000014'),
      BankInfo(code: '057', name: 'Zenith Bank PLC', logoEmoji: '🟥', nibssCode: '000015'),
      BankInfo(code: '070', name: 'Fidelity Bank PLC', logoEmoji: '', nibssCode: '000007'),
      BankInfo(code: '50515', name: 'Moniepoint MFB', logoEmoji: '', nibssCode: '090129'),
      BankInfo(code: '100004', name: 'OPay Digital Services', logoEmoji: '🟩', nibssCode: '090304'),
      BankInfo(code: '100033', name: 'PalmPay Microfinance Bank', logoEmoji: '🟣', nibssCode: '090336'),
      BankInfo(code: '011', name: 'First Bank of Nigeria', logoEmoji: '', nibssCode: '000016'),
      BankInfo(code: '033', name: 'United Bank for Africa (UBA)', logoEmoji: '', nibssCode: '000004'),
      BankInfo(code: '232', name: 'Sterling Bank PLC', logoEmoji: '🟤', nibssCode: '000001'),
      BankInfo(code: '035', name: 'Wema Bank PLC', logoEmoji: '🟣', nibssCode: '000017'),
      BankInfo(code: '050', name: 'Ecobank Nigeria', logoEmoji: '', nibssCode: '000010'),
    ];
  }

  // 2. NIBSS Account Name Enquiry / Resolution
  static Future<AccountResolutionResult> resolveAccountName({
    required String accountNumber,
    required String bankCode,
  }) async {
    final bankList = getCommercialBanks();
    final matchingBanks = bankList.where((b) => b.code == bankCode);
    if (matchingBanks.isEmpty || !RegExp(r'^\d{10}$').hasMatch(accountNumber)) {
      return AccountResolutionResult(
        success: false,
        accountNumber: accountNumber,
        accountName: '',
        bankName: matchingBanks.isEmpty ? '' : matchingBanks.first.name,
        bankCode: bankCode,
        errorMessage: 'Enter a valid 10 digit account number and select a supported bank.',
      );
    }
    final bank = matchingBanks.first;
    final configuredUrl = ApiService.authBaseUrl.trim();
    if (configuredUrl.isEmpty || !SecurityService.isAllowedEndpointUri(configuredUrl)) {
      return AccountResolutionResult(
        success: false,
        accountNumber: accountNumber,
        accountName: '',
        bankName: bank.name,
        bankCode: bankCode,
        errorMessage: 'Secure banking endpoint is not configured.',
      );
    }

    try {
      final token = _effectiveToken;
      final response = await http.post(
        Uri.parse('$configuredUrl/api/v1/transfers/name-enquiry'),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'accountNumber': accountNumber,
          'bankCode': bankCode,
        }),
      ).timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return AccountResolutionResult(
          success: true,
          accountNumber: accountNumber,
          accountName: data['account_name'] ?? 'Validated Account Holder',
          bankName: bank.name,
          bankCode: bankCode,
          bvnMasked: data['bvn_masked']?.toString(),
        );
      }
    } catch (_) {
      // A name enquiry must never be fabricated or treated as verified offline.
    }

    return AccountResolutionResult(
      success: false,
      accountNumber: accountNumber,
      accountName: '',
      bankName: bank.name,
      bankCode: bankCode,
      errorMessage: 'Account name verification is unavailable. Please try again later.',
    );
  }

  // 3. NIBSS Instant Interbank Transfer Execution (NIP Engine)
  static Future<TransferExecutionResult> executeInterbankTransfer({
    required String accountNumber,
    required String bankCode,
    required String bankName,
    required String recipientName,
    required double amount,
    String? narration,
    String? sessionId,
    String? sourceAccountId,
    String? stepUpCode,
    String? transactionPin,
  }) async {
    const ref = '';
    final sess = sessionId ?? '';
    double fee = 0.0;
    if (amount <= 0 || !amount.isFinite || !RegExp(r'^\d{10}$').hasMatch(accountNumber)) {
      return TransferExecutionResult(
        success: false,
        reference: ref,
        sessionId: sess,
        amount: amount,
        fee: fee,
        recipientName: recipientName,
        bankName: bankName,
        accountNumber: accountNumber,
        status: 'FAILED',
        message: 'Transfer details are invalid.',
        timestamp: DateTime.now(),
      );
    }

    final configuredUrl = ApiService.authBaseUrl.trim();
    final token = _effectiveToken;
    if (configuredUrl.isEmpty ||
        !SecurityService.isAllowedEndpointUri(configuredUrl) ||
        token == null) {
      return TransferExecutionResult(
        success: false,
        reference: ref,
        sessionId: sess,
        amount: amount,
        fee: fee,
        recipientName: recipientName,
        bankName: bankName,
        accountNumber: accountNumber,
        status: 'FAILED',
        message: 'Authenticated transfer session is required.',
        timestamp: DateTime.now(),
      );
    }

    try {
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };
      if (stepUpCode != null && stepUpCode.isNotEmpty) {
        headers['X-StepUp-Code'] = SecurityService.sanitizeTextInput(stepUpCode, maxLength: 32);
      }
      final cleanPin = transactionPin?.trim() ?? '';
      if (cleanPin.isNotEmpty) {
        headers['X-Transaction-Pin'] = cleanPin;
      }

      final response = await http.post(
        Uri.parse('$configuredUrl/api/v1/transfers'),
        headers: headers,
        body: jsonEncode({
          'idempotencyKey': SecurityService.generateIdempotencyKey('mob'),
          'destinationBankCode': bankCode,
          'destinationBankName': SecurityService.sanitizeTextInput(bankName, maxLength: 80),
          'destinationAccountNumber': accountNumber,
          'destinationAccountName': SecurityService.sanitizeTextInput(recipientName, maxLength: 100),
          'amountMinor': (amount * 100).round(),
          'narration': SecurityService.sanitizeTextInput(
            narration ?? 'Transfer from Tranzfa',
            maxLength: 80,
          ),
          if (cleanPin.isNotEmpty) 'pin': cleanPin,
        }),
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode == 200 || response.statusCode == 202) {
        final decoded = jsonDecode(response.body);
        final data = decoded is Map<String, dynamic> && decoded['data'] is Map<String, dynamic>
            ? decoded['data'] as Map<String, dynamic>
            : decoded;
        final status = data is Map<String, dynamic> ? (data['status'] ?? '').toString().toUpperCase() : '';
        final accepted = {'COMPLETED', 'SUCCESS', 'SUCCEEDED', 'SUCCESSFUL', 'PENDING', 'PROCESSING', 'ACCEPTED', 'HELD_FOR_REVIEW', 'PENDING_VERIFICATION'}.contains(status);
        fee = data is Map<String, dynamic> ? ((data['fee'] as num?)?.toDouble() ?? 0.0) : 0.0;
        return TransferExecutionResult(
          success: accepted,
          reference: (data['reference'] ?? data['transaction_id'])?.toString() ?? '',
          sessionId: (data['sessionId'] ?? data['session_id'])?.toString() ?? '',
          amount: amount,
          fee: fee,
          recipientName: recipientName,
          bankName: bankName,
          accountNumber: accountNumber,
          status: status.isEmpty ? 'UNKNOWN' : status,
          message: data['message']?.toString() ?? (accepted ? 'Transfer accepted by the banking provider.' : 'The banking service did not confirm the transfer outcome.'),
          timestamp: DateTime.now(),
        );
      }
      final definitelyRejected = {400, 401, 403, 404, 422}.contains(response.statusCode);
      return TransferExecutionResult(
        success: false,
        reference: '',
        sessionId: '',
        amount: amount,
        fee: fee,
        recipientName: recipientName,
        bankName: bankName,
        accountNumber: accountNumber,
        status: definitelyRejected ? 'FAILED' : 'UNKNOWN',
        message: definitelyRejected
            ? 'Transfer request was rejected by the banking service.'
            : 'Transfer status could not be confirmed. Check transaction history before retrying.',
        timestamp: DateTime.now(),
      );
    } catch (_) {
      return TransferExecutionResult(
        success: false,
        reference: '',
        sessionId: '',
        amount: amount,
        fee: fee,
        recipientName: recipientName,
        bankName: bankName,
        accountNumber: accountNumber,
        status: 'UNKNOWN',
        message: 'Transfer status could not be confirmed. Check transaction history before retrying.',
        timestamp: DateTime.now(),
      );
    }
  }

  // 4. Generate Dedicated Virtual Account (NUBAN Engine)
  static Future<VirtualAccountResult> generateVirtualAccount({
    required String bvnOrNin,
    required String preferredBankCode,
  }) async {
    return VirtualAccountResult(
      success: false,
      accountNumber: '',
      bankName: '',
      bankCode: preferredBankCode,
      accountName: '',
      routingCode: '',
      message: 'Account provisioning is not connected to a banking provider yet.',
    );
  }

  // 5. KYC Tier Verification (BVN / NIN Verification)
  static Future<KycVerificationResult> verifyBvnOrNin({
    required String bvnOrNin,
    required String dateOfBirth,
  }) async {
    return KycVerificationResult(
      success: false,
      tierLevel: 1,
      verifiedName: 'Unverified',
      bvnMasked: '',
      dailyTransferLimit: 50000.0,
      message: 'Identity verification is not connected to an approved provider yet.',
    );
  }
}
