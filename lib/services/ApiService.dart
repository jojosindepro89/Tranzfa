import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'SecurityService.dart';
import 'package:http/http.dart' as http;
import 'PushNotificationService.dart';

class ApiService {
  // The legacy URL is retained for existing non-auth screens. Point API_BASE_URL
  // and AUTH_API_BASE_URL at the deployed Spring service for a connected build.
  static String baseUrl = const String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );
  static String authBaseUrl = const String.fromEnvironment(
    'AUTH_API_BASE_URL',
    defaultValue: String.fromEnvironment('API_BASE_URL'),
  );

  static String? _jwtToken;
  static String? _refreshToken;
  static String? get jwtToken => _jwtToken;
  static void clearSession() {
    _jwtToken = null;
    _refreshToken = null;
  }

  static Future<void> logout() async {
    final refreshToken = _refreshToken;
    if (_jwtToken != null && authBaseUrl.trim().isNotEmpty) {
      try {
        await http.post(
          Uri.parse('$authBaseUrl/api/v1/auth/logout'),
          headers: {
            ..._getHeaders(),
            if (refreshToken != null && refreshToken.isNotEmpty) 'X-Refresh-Token': refreshToken,
          },
        ).timeout(const Duration(seconds: 10));
      } catch (_) {}
    }
    clearSession();
  }
  static final String _deviceId = _createDeviceId();
  static bool _pushRefreshListening = false;

  static Future<Map<String, dynamic>?> fetchCurrentProfile() async {
    if (_jwtToken == null || authBaseUrl.trim().isEmpty) return null;
    try {
      final response = await http.get(
        Uri.parse('$authBaseUrl/api/v1/auth/me'),
        headers: _getHeaders(),
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      return _responseData(_decodeObject(response.body));
    } catch (_) {
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>> fetchNotifications() async {
    if (_jwtToken == null || authBaseUrl.trim().isEmpty) return [];
    try {
      final response = await http.get(
        Uri.parse('$authBaseUrl/api/v1/notifications'),
        headers: _getHeaders(),
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return [];
      final decoded = jsonDecode(response.body);
      if (decoded is! List) return [];
      return decoded.whereType<Map<String, dynamic>>().toList();
    } catch (_) {
      return [];
    }
  }

  static Future<bool> markNotificationRead(int id) async {
    if (_jwtToken == null || authBaseUrl.trim().isEmpty) return false;
    try {
      final response = await http.patch(
        Uri.parse('$authBaseUrl/api/v1/notifications/$id/read'),
        headers: _getHeaders(),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 204;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> markAllNotificationsRead() async {
    if (_jwtToken == null || authBaseUrl.trim().isEmpty) return false;
    try {
      final response = await http.patch(
        Uri.parse('$authBaseUrl/api/v1/notifications/read-all'),
        headers: _getHeaders(),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> registerPushToken(String token) async {
    if (_jwtToken == null || authBaseUrl.trim().isEmpty) return false;
    try {
      final platform = switch (defaultTargetPlatform) {
        TargetPlatform.iOS => 'ios',
        TargetPlatform.android => 'android',
        _ => 'other',
      };
      final response = await http.post(
        Uri.parse('$authBaseUrl/api/v1/notifications/devices'),
        headers: _getHeaders(),
        body: jsonEncode({'token': token, 'platform': platform, 'deviceId': _deviceId}),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200 || response.statusCode == 201 || response.statusCode == 204;
    } catch (_) {
      return false;
    }
  }

  static Future<void> unregisterPushToken(String token) async {
    if (_jwtToken == null || authBaseUrl.trim().isEmpty) return;
    try {
      await http.delete(
        Uri.parse('$authBaseUrl/api/v1/notifications/devices'),
        headers: _getHeaders(),
        body: jsonEncode({'token': token, 'platform': 'unknown', 'deviceId': _deviceId}),
      ).timeout(const Duration(seconds: 10));
    } catch (_) {}
  }

  static Future<bool?> getMarketingOptIn() async {
    if (_jwtToken == null || authBaseUrl.trim().isEmpty) return null;
    try {
      final response = await http.get(
        Uri.parse('$authBaseUrl/api/v1/notifications/devices/marketing-consent'),
        headers: _getHeaders(),
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      return _decodeObject(response.body)['marketingOptIn'] == true;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> setMarketingOptIn(bool enabled) async {
    if (_jwtToken == null || authBaseUrl.trim().isEmpty) return false;
    try {
      final response = await http.patch(
        Uri.parse('$authBaseUrl/api/v1/notifications/devices/marketing-consent'),
        headers: _getHeaders(),
        body: jsonEncode({'marketingOptIn': enabled}),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (_) {
      return false;
    }
  }

  static void listenForPushTokenRefreshes() {
    if (_pushRefreshListening) return;
    if (!PushNotificationService.isInitialized) return;
    _pushRefreshListening = true;
    try {
      PushNotificationService.tokenRefreshes.listen((token) => registerPushToken(token));
    } catch (_) {
      _pushRefreshListening = false;
    }
  }

  static String _createDeviceId() {
    final random = Random.secure();
    return List.generate(32, (_) => random.nextInt(16).toRadixString(16)).join();
  }

  static void setCustomBaseUrl(String url) {
    final trimmed = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isNotEmpty && !SecurityService.isAllowedEndpointUri(trimmed)) {
      throw ArgumentError('Only secure HTTPS endpoints are permitted.');
    }
    baseUrl = trimmed;
    authBaseUrl = trimmed;
  }

  // Headers generator with JWT authorization
  static Map<String, String> get authorizationHeaders => _getHeaders();

  static Map<String, String> _getHeaders() {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (_jwtToken != null && _jwtToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_jwtToken';
    }
    return headers;
  }

  static Map<String, dynamic> _decodeObject(String body) {
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) return decoded;
    throw const FormatException('Expected a JSON object from the authentication service.');
  }

  static Map<String, dynamic> _responseData(Map<String, dynamic> response) {
    final data = response['data'];
    return data is Map<String, dynamic> ? data : response;
  }

  static Future<Map<String, dynamic>> initiatePhoneRegistration(String phone) async {
    if (authBaseUrl.trim().isEmpty) {
      return {'success': false, 'message': 'Authentication server is not configured.'};
    }
    try {
      final response = await http.post(
        Uri.parse('$authBaseUrl/api/v1/auth/initiate-phone'),
        headers: _getHeaders(),
        body: jsonEncode({'phone': phone, 'channel': 'SMS'}),
      ).timeout(const Duration(seconds: 15));
      final body = _decodeObject(response.body);
      if (response.statusCode == 200) {
        return {'success': true, 'message': body['message'] ?? 'Verification code sent.'};
      }
      return {'success': false, 'message': _errorMessage(body, response.statusCode)};
    } catch (_) {
      return {'success': false, 'message': 'Could not send the verification code. Check your connection and try again.'};
    }
  }

  static Future<Map<String, dynamic>> verifyRegistrationOtp({
    required String phone,
    required String otp,
  }) async {
    if (authBaseUrl.trim().isEmpty) {
      return {'success': false, 'message': 'Authentication server is not configured.'};
    }
    try {
      final response = await http.post(
        Uri.parse('$authBaseUrl/api/v1/auth/otp/verify'),
        headers: _getHeaders(),
        body: jsonEncode({'identifier': phone, 'otpCode': otp, 'purpose': 'REGISTRATION'}),
      ).timeout(const Duration(seconds: 15));
      final body = _decodeObject(response.body);
      final data = _responseData(body);
      if (response.statusCode == 200 && data['verified'] == true) {
        return {'success': true, 'verificationToken': data['verificationToken']};
      }
      return {'success': false, 'message': _errorMessage(body, response.statusCode)};
    } catch (_) {
      return {'success': false, 'message': 'Could not verify the code. Check your connection and try again.'};
    }
  }

  static Future<Map<String, dynamic>> createPersonalAccount({
    required String phone,
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    required String verificationToken,
    String? dateOfBirth,
    String? bvnOrNin,
    bool marketingOptIn = false,
  }) async {
    if (authBaseUrl.trim().isEmpty) {
      return {'success': false, 'message': 'Authentication server is not configured.'};
    }
    try {
      final response = await http.post(
        Uri.parse('$authBaseUrl/api/v1/auth/personal-details'),
        headers: _getHeaders(),
        body: jsonEncode({
          'phone': phone,
          'firstName': firstName,
          'lastName': lastName,
          'email': email.trim().toLowerCase(),
          'password': password,
          'verificationToken': verificationToken,
          if (dateOfBirth != null) 'dateOfBirth': dateOfBirth,
          if (bvnOrNin != null && bvnOrNin.isNotEmpty) 'bvnOrNin': bvnOrNin,
          'marketingOptIn': marketingOptIn,
        }),
      ).timeout(const Duration(seconds: 20));
      final body = _decodeObject(response.body);
      final data = _responseData(body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        final token = data['accessToken']?.toString();
        if (token == null || token.isEmpty) {
          return {'success': false, 'message': 'Account was created but the server did not issue a login token.'};
        }
        _jwtToken = token;
        _refreshToken = data['refreshToken']?.toString();
        return {'success': true, 'user': data['user'], 'token': token};
      }
      return {'success': false, 'message': _errorMessage(body, response.statusCode)};
    } catch (_) {
      return {'success': false, 'message': 'Could not create your account. Check your connection and try again.'};
    }
  }

  static String _errorMessage(Map<String, dynamic> response, int statusCode) {
    final data = _responseData(response);
    return (response['message'] ?? data['message'] ?? response['error'] ??
        'Authentication failed (HTTP $statusCode).').toString();
  }

  // ------------------------------------------------------------------
  // 1. LIVE USER LOGIN (POST /api/v1/auth/login)
  // ------------------------------------------------------------------
  static Future<Map<String, dynamic>> loginFactor1({
    required String email,
    required String password,
    String loginMethod = 'PASSWORD',
    String? pin,
  }) async {
    _jwtToken = null;
    _refreshToken = null;
    if (authBaseUrl.trim().isEmpty) {
      return {
        'success': false,
        'message': 'Authentication server is not configured. Set AUTH_API_BASE_URL to your Spring backend.',
      };
    }
    try {
      final cleanEmail = email.trim();
      final response = await http.post(
        Uri.parse('$authBaseUrl/api/v1/auth/login'),
        headers: _getHeaders(),
        body: jsonEncode({
          'identifier': cleanEmail,
          'loginMethod': loginMethod,
          if (loginMethod == 'PASSWORD') 'password': password,
          if (loginMethod == 'PIN') 'pin': pin,
          'userType': 'CUSTOMER',
          'deviceId': _deviceId,
          'deviceName': 'Tranzfa mobile app',
        }),
      ).timeout(const Duration(seconds: 15));

      final body = _decodeObject(response.body);
      final data = _responseData(body);

      if (response.statusCode == 200) {
        final accessToken = (data['accessToken'] ?? data['access_token'] ?? data['token'])?.toString();
        final requiresOtp = data['requiresOtp'] == true || data['requireOtp'] == true;
        if (accessToken != null && accessToken.isNotEmpty) {
          _jwtToken = accessToken;
          _refreshToken = data['refreshToken']?.toString();
        }
        if ((accessToken != null && accessToken.isNotEmpty) || requiresOtp) {
          return {
            'success': true,
            'requireOtp': requiresOtp,
            'email': cleanEmail,
            'user': data['user'],
            'token': accessToken,
            'otpRecipientMasked': data['otpRecipientMasked'],
            'message': data['message'] ?? body['message'] ?? 'Authentication successful.',
          };
        }
        return {
          'success': false,
          'message': data['message'] ?? body['message'] ?? 'Authentication service returned no access token.',
        };
      } else {
        return {
          'success': false,
          'message': _errorMessage(body, response.statusCode),
        };
      }
    } catch (e) {
      if (kDebugMode) debugPrint('ApiService loginFactor1 failed.');
      return {
        'success': false,
        'message': 'Could not reach the authentication service. Check the server address and your connection.',
      };
    }
  }

  // ------------------------------------------------------------------
  // 3. FACTOR 2: VERIFY LOGIN OTP (POST /api/v1/auth/otp/verify)
  // ------------------------------------------------------------------
  static Future<Map<String, dynamic>> verifyFactor2Otp({
    required String email,
    required String otp,
  }) async {
    try {
      var response = await http.post(
        Uri.parse('$authBaseUrl/api/v1/auth/otp/verify'),
        headers: _getHeaders(),
        body: jsonEncode({
          'identifier': email.trim(),
          'otpCode': otp.trim(),
          'purpose': 'LOGIN_2FA',
          'deviceId': _deviceId,
          'deviceName': 'Tranzfa mobile app',
        }),
      ).timeout(const Duration(seconds: 15));

      final body = _decodeObject(response.body);
      final data = _responseData(body);
      if (response.statusCode == 200) {
        final verified = data['verified'] == true || data['success'] == true;
        final authTokens = data['authTokens'];
        final accessToken = authTokens is Map<String, dynamic>
            ? (authTokens['accessToken'] ?? authTokens['access_token'])?.toString()
            : (data['accessToken'] ?? data['access_token'] ?? data['token'])?.toString();
        if (verified && accessToken != null && accessToken.isNotEmpty) {
          _jwtToken = accessToken;
          _refreshToken = authTokens is Map<String, dynamic>
              ? authTokens['refreshToken']?.toString()
              : data['refreshToken']?.toString();
          return {
            'success': true,
            'message': data['message'] ?? body['message'] ?? 'Verification successful.',
            'user': authTokens is Map<String, dynamic> ? authTokens['user'] : data['user'],
            'token': accessToken,
          };
        }
        return {
          'success': false,
          'message': data['message'] ?? body['message'] ?? 'The OTP response did not include an access token.',
        };
      }
      return {'success': false, 'message': _errorMessage(body, response.statusCode)};
    } catch (e) {
      if (kDebugMode) debugPrint('ApiService verifyFactor2Otp failed.');
      return {'success': false, 'message': 'Could not verify the code. Check your connection and try again.'};
    }
  }

  // ------------------------------------------------------------------
  // 4. FACTOR 3: VERIFY TRANSACTION PIN (POST /api/v1/auth/pin/verify)
  // ------------------------------------------------------------------
  static Future<Map<String, dynamic>> verifyFactor3Pin({
    required String pin,
    String userId = '',
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$authBaseUrl/api/v1/auth/pin/verify'),
        headers: _getHeaders(),
        body: jsonEncode({'pin': pin, 'userId': userId}),
      ).timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        return {'success': true, 'message': 'Transaction PIN verified.'};
      } else {
        final data = _decodeObject(response.body);
        return {'success': false, 'message': _errorMessage(data, response.statusCode)};
      }
    } catch (e) {
      if (kDebugMode) debugPrint('ApiService verifyFactor3Pin failed.');
      return {'success': false, 'message': 'Could not verify your PIN. Check your connection and try again.'};
    }
  }

  // ------------------------------------------------------------------
  // 5. REFRESH SESSION TOKEN (POST /api/v1/auth/refresh-token)
  // ------------------------------------------------------------------
  static Future<bool> refreshSession() async {
    final token = _refreshToken?.trim();
    if (token == null ||
        token.isEmpty ||
        authBaseUrl.trim().isEmpty ||
        !SecurityService.isAllowedEndpointUri(authBaseUrl)) {
      return false;
    }
    try {
      final response = await http.post(
        Uri.parse('$authBaseUrl/api/v1/auth/refresh-token'),
        headers: _getHeaders(),
        body: jsonEncode({'refreshToken': token}),
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = _responseData(_decodeObject(response.body));
        final nextAccess =
            (data['accessToken'] ?? data['access_token'] ?? data['token'])
                ?.toString();
        if (nextAccess != null && nextAccess.isNotEmpty) {
          _jwtToken = nextAccess;
          final nextRefresh = data['refreshToken']?.toString();
          if (nextRefresh != null && nextRefresh.isNotEmpty) {
            _refreshToken = nextRefresh;
          }
          return true;
        }
      }
    } catch (_) {
      if (kDebugMode) debugPrint('ApiService refreshSession failed.');
    }
    return false;
  }

  static bool get _hasValidLegacyServiceEndpoint =>
      _jwtToken != null &&
      _jwtToken!.isNotEmpty &&
      baseUrl.trim().isNotEmpty &&
      SecurityService.isAllowedEndpointUri(baseUrl);

  // ------------------------------------------------------------------
  // 6. CARD ISSUING API (POST /api/v1/cards/issue)
  // ------------------------------------------------------------------
  static Future<Map<String, dynamic>> issuePaymentCard({
    required String cardBrand,
    required String cardType,
    required String cardholderName,
  }) async {
    if (!_hasValidLegacyServiceEndpoint) {
      return {'success': false, 'message': 'Authenticated card server session is required.'};
    }
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/v1/cards/issue'),
        headers: _getHeaders(),
        body: jsonEncode({
          'card_brand': cardBrand,
          'card_type': cardType,
          'cardholder_name': cardholderName,
          'daily_limit_cents': 5000000,
        }),
      ).timeout(const Duration(seconds: 6));

      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = _decodeObject(response.body);
        return {'success': true, 'data': _responseData(body)};
      }
      return {'success': false, 'message': 'Card issuance is unavailable (HTTP ${response.statusCode}).'};
    } catch (_) {
      return {'success': false, 'message': 'Card issuance service is unavailable. Please try again later.'};
    }
  }

  // ------------------------------------------------------------------
  // 7. TRANZFA GLOBAL USD & STABLECOIN API SUITE
  // ------------------------------------------------------------------
  static Future<Map<String, dynamic>> fetchGlobalDashboard() async {
    if (!_hasValidLegacyServiceEndpoint) return {};
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/global/dashboard'),
        headers: _getHeaders(),
      ).timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
    } catch (_) {
      if (kDebugMode) debugPrint('ApiService fetchGlobalDashboard failed.');
    }
    return {};
  }

  static Future<Map<String, dynamic>> fetchGlobalUsdAccount() async {
    if (!_hasValidLegacyServiceEndpoint) return {};
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/global/account'),
        headers: _getHeaders(),
      ).timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
    } catch (_) {
      if (kDebugMode) debugPrint('ApiService fetchGlobalUsdAccount failed.');
    }
    return {};
  }

  static Future<Map<String, dynamic>> fetchGlobalAssetsAndNetworks() async {
    if (!_hasValidLegacyServiceEndpoint) return {};
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/global/assets'),
        headers: _getHeaders(),
      ).timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
    } catch (_) {
      if (kDebugMode) debugPrint('ApiService fetchGlobalAssetsAndNetworks failed.');
    }
    return {};
  }

  static Future<Map<String, dynamic>> requestFxQuote({
    required String sourceCurrency,
    required String destinationCurrency,
    required double amount,
  }) async {
    if (!_hasValidLegacyServiceEndpoint) {
      return {'success': false, 'message': 'Authenticated server session is required.'};
    }
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/global/quote'),
        headers: _getHeaders(),
        body: jsonEncode({
          'sourceCurrency': sourceCurrency,
          'destinationCurrency': destinationCurrency,
          'amount': amount,
        }),
      ).timeout(const Duration(seconds: 6));
      return jsonDecode(response.body);
    } catch (_) {
      return {'success': false, 'message': 'Unable to complete request. Check connection and retry.'};
    }
  }

  static Future<Map<String, dynamic>> executeFxConversion({
    required String quoteId,
    required String pin,
  }) async {
    if (!_hasValidLegacyServiceEndpoint || !SecurityService.isValidPinFormat(pin)) {
      return {'success': false, 'message': 'Authenticated session and valid PIN are required.'};
    }
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/global/convert'),
        headers: _getHeaders(),
        body: jsonEncode({'quoteId': quoteId, 'pin': pin}),
      ).timeout(const Duration(seconds: 6));
      return jsonDecode(response.body);
    } catch (_) {
      return {'success': false, 'message': 'Unable to complete FX conversion right now.'};
    }
  }

  static Future<Map<String, dynamic>> executeGlobalTransfer({
    required String recipientType,
    required String recipient,
    required double amount,
    required String currency,
    String network = 'solana',
    Map<String, dynamic>? bankDetails,
    String memo = '',
  }) async {
    if (!_hasValidLegacyServiceEndpoint) {
      return {'success': false, 'message': 'Authenticated server session is required.'};
    }
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/global/transfer'),
        headers: _getHeaders(),
        body: jsonEncode({
          'recipientType': recipientType,
          'recipient': recipient,
          'amount': amount,
          'currency': currency,
          'network': network,
          'bankDetails': bankDetails,
          'memo': memo,
        }),
      ).timeout(const Duration(seconds: 8));
      return jsonDecode(response.body);
    } catch (_) {
      return {'success': false, 'message': 'Unable to complete international transfer right now.'};
    }
  }

  static Future<Map<String, dynamic>> fetchDepositAddress({
    required String asset,
    required String network,
  }) async {
    if (!_hasValidLegacyServiceEndpoint) {
      return {'success': false, 'message': 'Authenticated server session is required.'};
    }
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/global/deposit/address'),
        headers: _getHeaders(),
        body: jsonEncode({'asset': asset, 'network': network}),
      ).timeout(const Duration(seconds: 6));
      return jsonDecode(response.body);
    } catch (_) {
      return {'success': false, 'message': 'Unable to complete request. Check connection and retry.'};
    }
  }

  static Future<Map<String, dynamic>> executeStablecoinWithdrawal({
    required String asset,
    required String network,
    required String walletAddress,
    required double amount,
  }) async {
    if (!_hasValidLegacyServiceEndpoint) {
      return {'success': false, 'message': 'Authenticated server session is required.'};
    }
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/global/withdraw'),
        headers: _getHeaders(),
        body: jsonEncode({
          'asset': asset,
          'network': network,
          'walletAddress': walletAddress,
          'amount': amount,
        }),
      ).timeout(const Duration(seconds: 8));
      return jsonDecode(response.body);
    } catch (_) {
      return {'success': false, 'message': 'Unable to complete withdrawal right now.'};
    }
  }

  static Future<Map<String, dynamic>> executeCardSpendAuthorization({
    required String merchantName,
    required double amount,
    String fundingAsset = 'USDC',
  }) async {
    if (!_hasValidLegacyServiceEndpoint) {
      return {'success': false, 'message': 'Authenticated server session is required.'};
    }
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/global/cards/spend'),
        headers: _getHeaders(),
        body: jsonEncode({
          'merchantName': merchantName,
          'amount': amount,
          'fundingAsset': fundingAsset,
        }),
      ).timeout(const Duration(seconds: 6));
      return jsonDecode(response.body);
    } catch (_) {
      return {'success': false, 'message': 'Unable to complete request. Check connection and retry.'};
    }
  }

  // ------------------------------------------------------------------
  // 9. AI ASSISTANT API
  // ------------------------------------------------------------------
  static Future<Map<String, dynamic>> sendAiChatPrompt({
    required String message,
    List<Map<String, String>> history = const [],
    Map<String, dynamic>? accountContext,
    List<Map<String, dynamic>> attachments = const [],
  }) async {
    if (_jwtToken == null || authBaseUrl.trim().isEmpty) {
      return {'success': false, 'message': 'Sign in and connect to the Tranzfa server to use the assistant.'};
    }
    try {
      final response = await http.post(
        Uri.parse('$authBaseUrl/api/v1/ai/chat'),
        headers: _getHeaders(),
        body: jsonEncode({
          'message': message,
          'history': history,
          if (accountContext != null) 'accountContext': accountContext,
          if (attachments.isNotEmpty) 'attachments': attachments,
        }),
      ).timeout(const Duration(seconds: 50));
      final decoded = _decodeObject(response.body);
      final data = _responseData(decoded);
      if (response.statusCode >= 200 && response.statusCode < 300) return data;
      return {
        'success': false,
        'message': data['message']?.toString() ?? 'The assistant could not process that request.',
      };
    } catch (_) {
      return {'success': false, 'message': 'The assistant is unavailable. Check your connection and try again.'};
    }
  }

  static Future<bool?> getAiAccountDataConsent() async {
    if (_jwtToken == null || authBaseUrl.trim().isEmpty) return null;
    try {
      final response = await http.get(
        Uri.parse('$authBaseUrl/api/v1/ai/data-consent'),
        headers: _getHeaders(),
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      final data = _responseData(_decodeObject(response.body));
      return data['approved'] == true;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> setAiAccountDataConsent(bool approved) async {
    if (_jwtToken == null || authBaseUrl.trim().isEmpty) return false;
    try {
      final response = await http.put(
        Uri.parse('$authBaseUrl/api/v1/ai/data-consent'),
        headers: _getHeaders(),
        body: jsonEncode({'approved': approved}),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>> getAiInsights({
    Map<String, dynamic>? accountContext,
  }) async {
    final targetBase = authBaseUrl.trim().isNotEmpty ? authBaseUrl : baseUrl;
    if (_jwtToken == null || targetBase.trim().isEmpty) {
      return {'success': false, 'message': 'AI insights are unavailable until the service is connected.'};
    }
    try {
      final uri = Uri.parse('$targetBase/api/v1/ai/insights');
      final response = accountContext != null
          ? await http.post(
              uri,
              headers: _getHeaders(),
              body: jsonEncode(accountContext),
            ).timeout(const Duration(seconds: 15))
          : await http.get(
              uri,
              headers: _getHeaders(),
            ).timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return _responseData(_decodeObject(response.body));
      }
    } catch (e) {
      if (kDebugMode) debugPrint('ApiService getAiInsights failed.');
    }
    return {'success': false, 'message': 'AI insights are unavailable until the service is connected.'};
  }

  static Future<Map<String, dynamic>> transcribeAiVoice({
    required Uint8List audioBytes,
    String filename = 'voiceNote.m4a',
  }) async {
    if (_jwtToken == null || authBaseUrl.trim().isEmpty) {
      return {
        'success': false,
        'message': 'Sign in and connect to the Tranzfa server to use voice notes.',
      };
    }
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$authBaseUrl/api/v1/ai/transcribe'),
      );
      request.headers.addAll({
        'Accept': 'application/json',
        if (_jwtToken != null && _jwtToken!.isNotEmpty)
          'Authorization': 'Bearer $_jwtToken',
      });
      request.files.add(
        http.MultipartFile.fromBytes('file', audioBytes, filename: filename),
      );
      final streamed = await request.send().timeout(const Duration(seconds: 45));
      final response = await http.Response.fromStream(streamed);
      final decoded = _decodeObject(response.body);
      final data = _responseData(decoded);
      if (response.statusCode >= 200 && response.statusCode < 300) return data;
      return {
        'success': false,
        'message': data['message']?.toString() ?? 'Could not transcribe the voice note.',
      };
    } catch (_) {
      return {
        'success': false,
        'message': 'Voice transcription is unavailable. Check your connection and try again.',
      };
    }
  }

  static Future<Uint8List?> synthesizeAiSpeech(String text) async {
    if (_jwtToken == null || authBaseUrl.trim().isEmpty || text.trim().isEmpty) {
      return null;
    }
    try {
      final response = await http.post(
        Uri.parse('$authBaseUrl/api/v1/ai/speak'),
        headers: _getHeaders(),
        body: jsonEncode({'text': text}),
      ).timeout(const Duration(seconds: 45));
      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          response.bodyBytes.isNotEmpty) {
        return response.bodyBytes;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // ------------------------------------------------------------------
  // 8. TRANZFA AUTH, OTP, PASSKEY & PROFILE MANAGEMENT (NO CBS NEEDED)
  // ------------------------------------------------------------------

  static bool get hasAuthBackend => authBaseUrl.trim().isNotEmpty;
  static bool get hasLiveSession => hasAuthBackend && _jwtToken != null;

  static Future<Map<String, dynamic>> resendOtp({
    required String identifier,
    String purpose = 'REGISTRATION',
    String channel = 'SMS',
  }) async {
    if (!hasAuthBackend) {
      return {'success': false, 'message': 'Authentication server is not configured.'};
    }
    try {
      final response = await http.post(
        Uri.parse('$authBaseUrl/api/v1/auth/resend-otp'),
        headers: _getHeaders(),
        body: jsonEncode({
          'identifier': identifier.trim(),
          'purpose': purpose,
          'channel': channel,
        }),
      ).timeout(const Duration(seconds: 15));
      final body = _decodeObject(response.body);
      if (response.statusCode == 200) {
        return {'success': true, 'message': body['message'] ?? 'Code resent.'};
      }
      return {'success': false, 'message': _errorMessage(body, response.statusCode)};
    } catch (_) {
      return {'success': false, 'message': 'Unable to resend verification code.'};
    }
  }

  static Future<Map<String, dynamic>> forgotPassword({
    required String identifier,
    String channel = 'SMS',
  }) async {
    if (!hasAuthBackend) {
      return {'success': false, 'message': 'Authentication server is not configured.'};
    }
    try {
      final response = await http.post(
        Uri.parse('$authBaseUrl/api/v1/auth/password/forgot'),
        headers: _getHeaders(),
        body: jsonEncode({
          'identifier': identifier.trim(),
          'channel': channel.toUpperCase(),
        }),
      ).timeout(const Duration(seconds: 15));
      final body = _decodeObject(response.body);
      if (response.statusCode == 200) {
        return {'success': true, 'message': body['message'] ?? 'Verification code dispatched.'};
      }
      return {'success': false, 'message': _errorMessage(body, response.statusCode)};
    } catch (_) {
      return {'success': false, 'message': 'Could not send reset code. Check your connection.'};
    }
  }

  static Future<Map<String, dynamic>> verifyPasswordResetOtp({
    required String identifier,
    required String otp,
  }) async {
    if (!hasAuthBackend) {
      return {'success': false, 'message': 'Authentication server is not configured.'};
    }
    try {
      final response = await http.post(
        Uri.parse('$authBaseUrl/api/v1/auth/otp/verify'),
        headers: _getHeaders(),
        body: jsonEncode({
          'identifier': identifier.trim(),
          'otpCode': otp.trim(),
          'purpose': 'PASSWORD_RESET',
          'deviceId': _deviceId,
        }),
      ).timeout(const Duration(seconds: 15));
      final body = _decodeObject(response.body);
      final data = _responseData(body);
      if (response.statusCode == 200 && data['verified'] == true) {
        return {
          'success': true,
          'verificationToken': data['verificationToken']?.toString(),
          'message': data['message'] ?? body['message'] ?? 'Verified.',
        };
      }
      return {'success': false, 'message': _errorMessage(body, response.statusCode)};
    } catch (_) {
      return {'success': false, 'message': 'Could not verify code. Check your connection.'};
    }
  }

  static Future<Map<String, dynamic>> resetPassword({
    required String identifier,
    required String verificationToken,
    required String newPassword,
    required String confirmPassword,
  }) async {
    if (!hasAuthBackend) {
      return {'success': false, 'message': 'Authentication server is not configured.'};
    }
    try {
      final response = await http.post(
        Uri.parse('$authBaseUrl/api/v1/auth/password/reset'),
        headers: _getHeaders(),
        body: jsonEncode({
          'identifier': identifier.trim(),
          'verificationToken': verificationToken,
          'newPassword': newPassword,
          'confirmPassword': confirmPassword,
        }),
      ).timeout(const Duration(seconds: 15));
      final body = _decodeObject(response.body);
      if (response.statusCode == 200) {
        return {'success': true, 'message': body['message'] ?? 'Password reset successfully.'};
      }
      return {'success': false, 'message': _errorMessage(body, response.statusCode)};
    } catch (_) {
      return {'success': false, 'message': 'Could not reset password. Check your connection.'};
    }
  }

  static Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    if (!hasAuthBackend || _jwtToken == null) {
      return {'success': false, 'message': 'Signed-in session is required.'};
    }
    try {
      final response = await http.post(
        Uri.parse('$authBaseUrl/api/v1/auth/password/change'),
        headers: _getHeaders(),
        body: jsonEncode({
          'currentPassword': currentPassword,
          'newPassword': newPassword,
          'confirmPassword': confirmPassword,
        }),
      ).timeout(const Duration(seconds: 15));
      final body = _decodeObject(response.body);
      if (response.statusCode == 200) {
        return {'success': true, 'message': body['message'] ?? 'Password updated.'};
      }
      return {'success': false, 'message': _errorMessage(body, response.statusCode)};
    } catch (_) {
      return {'success': false, 'message': 'Could not change password. Check your connection.'};
    }
  }

  static Future<Map<String, dynamic>> setTransactionPin({
    required String pin,
    required String confirmPin,
  }) async {
    if (!hasAuthBackend || _jwtToken == null) {
      return {'success': false, 'message': 'Signed-in session is required.'};
    }
    try {
      final response = await http.post(
        Uri.parse('$authBaseUrl/api/v1/auth/pin/set'),
        headers: _getHeaders(),
        body: jsonEncode({'pin': pin, 'confirmPin': confirmPin}),
      ).timeout(const Duration(seconds: 12));
      final body = _decodeObject(response.body);
      if (response.statusCode == 200) {
        return {'success': true, 'message': body['message'] ?? 'Transaction PIN updated.'};
      }
      return {'success': false, 'message': _errorMessage(body, response.statusCode)};
    } catch (_) {
      return {'success': false, 'message': 'Could not update transaction PIN.'};
    }
  }

  static Future<Map<String, dynamic>> updateProfile({
    String? firstName,
    String? middleName,
    String? lastName,
    String? avatarUrl,
  }) async {
    if (!hasAuthBackend || _jwtToken == null) {
      return {'success': false, 'message': 'Signed-in session is required.'};
    }
    try {
      final response = await http.patch(
        Uri.parse('$authBaseUrl/api/v1/auth/profile'),
        headers: _getHeaders(),
        body: jsonEncode({
          if (firstName != null) 'firstName': firstName,
          if (middleName != null) 'middleName': middleName,
          if (lastName != null) 'lastName': lastName,
          if (avatarUrl != null) 'avatarUrl': avatarUrl,
        }),
      ).timeout(const Duration(seconds: 12));
      final body = _decodeObject(response.body);
      if (response.statusCode == 200) {
        return {'success': true, 'profile': _responseData(body)};
      }
      return {'success': false, 'message': _errorMessage(body, response.statusCode)};
    } catch (_) {
      return {'success': false, 'message': 'Could not update profile on server.'};
    }
  }

  static Future<Map<String, dynamic>> openBankAccount({
    String? dateOfBirth,
    String? bvnOrNin,
  }) async {
    if (!hasAuthBackend || _jwtToken == null) {
      return {'success': false, 'message': 'Signed-in session is required.'};
    }
    try {
      final response = await http.post(
        Uri.parse('$authBaseUrl/api/v1/accounts/open'),
        headers: _getHeaders(),
        body: jsonEncode({
          if (dateOfBirth != null && dateOfBirth.isNotEmpty) 'dateOfBirth': dateOfBirth,
          if (bvnOrNin != null && bvnOrNin.isNotEmpty) 'bvnOrNin': bvnOrNin,
        }),
      ).timeout(const Duration(seconds: 20));
      final body = _decodeObject(response.body);
      if (response.statusCode == 200) {
        return {
          'success': true,
          'profile': _responseData(body),
          'message': body['message'] ?? 'Bank account activated.',
        };
      }
      return {'success': false, 'message': _errorMessage(body, response.statusCode)};
    } catch (_) {
      return {'success': false, 'message': 'Bank account activation failed. Try again later.'};
    }
  }

  static Future<Map<String, dynamic>> registerDevicePasskey({
    String deviceName = 'Tranzfa Mobile Device',
  }) async {
    if (!hasAuthBackend || _jwtToken == null) {
      return {'success': false, 'message': 'Signed-in session is required.'};
    }
    try {
      final challengeRes = await http.post(
        Uri.parse('$authBaseUrl/api/v1/auth/passkey/register-challenge'),
        headers: _getHeaders(),
      ).timeout(const Duration(seconds: 12));
      final challengeBody = _decodeObject(challengeRes.body);
      if (challengeRes.statusCode != 200) {
        return {'success': false, 'message': _errorMessage(challengeBody, challengeRes.statusCode)};
      }
      final challengeData = _responseData(challengeBody);
      final challenge = challengeData['challenge']?.toString() ?? '';
      final credId = 'pk_${_deviceId.substring(0, 12)}';
      final registerRes = await http.post(
        Uri.parse('$authBaseUrl/api/v1/auth/passkey/register'),
        headers: _getHeaders(),
        body: jsonEncode({
          'credentialId': credId,
          'challenge': challenge,
          'deviceId': _deviceId,
          'deviceName': deviceName,
          'clientDataJson': base64UrlEncode(utf8.encode(jsonEncode({
            'type': 'webauthn.create',
            'challenge': challenge,
            'origin': 'https://tranzfa.io',
          }))),
          'attestationObject': base64UrlEncode(utf8.encode('tranzfa-android-keystore')),
        }),
      ).timeout(const Duration(seconds: 12));
      final regBody = _decodeObject(registerRes.body);
      if (registerRes.statusCode == 200 || registerRes.statusCode == 201) {
        return {'success': true, 'device': _responseData(regBody)};
      }
      return {'success': false, 'message': _errorMessage(regBody, registerRes.statusCode)};
    } catch (_) {
      return {'success': false, 'message': 'Could not register biometric passkey.'};
    }
  }

  static Future<List<Map<String, dynamic>>> listPasskeyDevices() async {
    if (!hasAuthBackend || _jwtToken == null) return const [];
    try {
      final res = await http.get(
        Uri.parse('$authBaseUrl/api/v1/auth/passkey/devices'),
        headers: _getHeaders(),
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final decoded = _decodeObject(res.body);
        final list = decoded['data'];
        if (list is List) {
          return list.whereType<Map<String, dynamic>>().toList();
        }
      }
    } catch (_) {}
    return const [];
  }

  static Future<Map<String, dynamic>> loginWithBiometricPasskey({
    required String identifier,
  }) async {
    if (!hasAuthBackend) {
      return {'success': false, 'message': 'Authentication server is not configured.'};
    }
    try {
      final cleanId = identifier.trim();
      final chalRes = await http.post(
        Uri.parse('$authBaseUrl/api/v1/auth/passkey/login-challenge?identifier=${Uri.encodeQueryComponent(cleanId)}'),
        headers: _getHeaders(),
      ).timeout(const Duration(seconds: 12));
      final chalBody = _decodeObject(chalRes.body);
      if (chalRes.statusCode != 200) {
        return {'success': false, 'message': _errorMessage(chalBody, chalRes.statusCode)};
      }
      final chalData = _responseData(chalBody);
      final challenge = chalData['challenge']?.toString() ?? '';
      final credId = 'pk_${_deviceId.substring(0, 12)}';
      final loginRes = await http.post(
        Uri.parse('$authBaseUrl/api/v1/auth/login'),
        headers: _getHeaders(),
        body: jsonEncode({
          'identifier': cleanId,
          'loginMethod': 'PASSKEY',
          'credentialId': credId,
          'challenge': challenge,
          'clientDataJson': base64UrlEncode(utf8.encode(jsonEncode({
            'type': 'webauthn.get',
            'challenge': challenge,
            'origin': 'https://tranzfa.io',
          }))),
          'authenticatorData': base64UrlEncode(utf8.encode('tranzfa-auth-data')),
          'signature': base64UrlEncode(utf8.encode('tranzfa-device-sig')),
          'userType': 'CUSTOMER',
          'deviceId': _deviceId,
          'deviceName': 'Tranzfa mobile app',
        }),
      ).timeout(const Duration(seconds: 15));
      final body = _decodeObject(loginRes.body);
      final data = _responseData(body);
      if (loginRes.statusCode == 200) {
        final accessToken = (data['accessToken'] ?? data['access_token'] ?? data['token'])?.toString();
        if (accessToken != null && accessToken.isNotEmpty) {
          _jwtToken = accessToken;
          _refreshToken = data['refreshToken']?.toString();
          return {
            'success': true,
            'requireOtp': data['requiresOtp'] == true,
            'user': data['user'],
            'token': accessToken,
          };
        }
        if (data['requiresOtp'] == true) {
          return {
            'success': true,
            'requireOtp': true,
            'otpRecipientMasked': data['otpRecipientMasked'],
            'message': data['message'] ?? 'Verification code required.',
          };
        }
      }
      return {'success': false, 'message': _errorMessage(body, loginRes.statusCode)};
    } catch (_) {
      return {'success': false, 'message': 'Biometric passkey sign-in failed.'};
    }
  }
}

