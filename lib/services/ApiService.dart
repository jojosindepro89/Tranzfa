import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'SecurityService.dart';
import 'package:http/http.dart' as http;
import 'PushNotificationService.dart';
import 'SecureVaultService.dart';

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

  static final http.Client httpClient = http.Client();
  static String? _jwtToken;
  static String? _refreshToken;
  static String? get jwtToken => _jwtToken;

  static bool hasFreshAccessToken({
    Duration minRemaining = const Duration(seconds: 90),
  }) {
    final token = _jwtToken?.trim();
    if (token == null || token.isEmpty) return false;
    try {
      final parts = token.split('.');
      if (parts.length < 2) return false;
      final normalized = base64Url.normalize(parts[1]);
      final payload = jsonDecode(utf8.decode(base64Url.decode(normalized)));
      if (payload is! Map<String, dynamic>) return false;
      final expSeconds = (payload['exp'] as num?)?.toInt();
      if (expSeconds == null) return false;
      final expiry = DateTime.fromMillisecondsSinceEpoch(expSeconds * 1000);
      return expiry.isAfter(DateTime.now().add(minRemaining));
    } catch (_) {
      return false;
    }
  }

  static Future<void> warmUpBackend() async {
    final rawUrl = _effectiveServiceBaseUrl;
    if (rawUrl.isEmpty || !SecurityService.isAllowedEndpointUri(rawUrl)) {
      return;
    }
    try {
      await httpClient
          .get(Uri.parse('$rawUrl/actuator/health'))
          .timeout(const Duration(seconds: 6));
    } catch (_) {}
  }
  static void clearSession() {
    _jwtToken = null;
    _refreshToken = null;
  }

  @visibleForTesting
  static void setSessionForTest(String jwtToken, {String? refreshToken}) {
    _jwtToken = jwtToken;
    _refreshToken = refreshToken;
  }

  static Future<void> logout() async {
    final refreshToken = _refreshToken;
    if (_jwtToken != null && authBaseUrl.trim().isNotEmpty) {
      try {
        await httpClient.post(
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
  static String get _deviceId => SecureVaultService.deviceId;
  static bool _pushRefreshListening = false;

  static Future<Map<String, dynamic>?> fetchCurrentProfile() async {
    if (_jwtToken == null || authBaseUrl.trim().isEmpty) return null;
    try {
      final response = await httpClient.get(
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
      final response = await httpClient.get(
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
      final response = await httpClient.patch(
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
      final response = await httpClient.patch(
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
      final response = await httpClient.post(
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
      await httpClient.delete(
        Uri.parse('$authBaseUrl/api/v1/notifications/devices'),
        headers: _getHeaders(),
        body: jsonEncode({'token': token, 'platform': 'unknown', 'deviceId': _deviceId}),
      ).timeout(const Duration(seconds: 10));
    } catch (_) {}
  }

  static Future<bool?> getMarketingOptIn() async {
    if (_jwtToken == null || authBaseUrl.trim().isEmpty) return null;
    try {
      final response = await httpClient.get(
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
      final response = await httpClient.patch(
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

  static const Duration _authTimeout = Duration(seconds: 25);

  static Map<String, dynamic> _decodeObject(String body) {
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) return decoded;
    throw const FormatException('Expected a JSON object from the authentication service.');
  }

  static Map<String, dynamic>? _tryDecodeObject(String body) {
    if (body.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic> _responseData(Map<String, dynamic> response) {
    final data = response['data'];
    return data is Map<String, dynamic> ? data : response;
  }

  static bool _isLoopbackUrl(String rawUrl) {
    final host = Uri.tryParse(rawUrl.trim())?.host.toLowerCase();
    return host == '127.0.0.1' ||
        host == 'localhost' ||
        host == '10.0.2.2' ||
        host == '::1';
  }

  static Map<String, dynamic> _httpErrorResult(
    http.Response response,
    String actionPrefix,
  ) {
    final body = _tryDecodeObject(response.body);
    if (body != null) {
      return {'success': false, 'message': _errorMessage(body, response.statusCode)};
    }
    return {
      'success': false,
      'message': '$actionPrefix Server error (HTTP ${response.statusCode}). Please try again.',
    };
  }

  static Map<String, dynamic> _exceptionErrorResult(
    Object error,
    String actionPrefix,
  ) {
    if (kDebugMode) {
      debugPrint('ApiService error ($actionPrefix): ${error.runtimeType}');
    }
    if (error is TimeoutException) {
      return {
        'success': false,
        'message': '$actionPrefix Server took too long to respond. Please try again.',
      };
    }
    if (error is FormatException) {
      return {
        'success': false,
        'message': '$actionPrefix Server returned an unexpected response.',
      };
    }
    if (_isLoopbackUrl(authBaseUrl)) {
      return {
        'success': false,
        'message':
            '$actionPrefix Cannot reach local backend ($authBaseUrl). Reconnect USB and run adb reverse tcp:8080 tcp:8080.',
      };
    }
    return {
      'success': false,
      'message': '$actionPrefix Check your connection and try again.',
    };
  }

  @visibleForTesting
  static Future<http.Response> Function(
    Uri uri,
    Map<String, String> headers,
    String body,
  )? testAuthPostOverride;

  static Future<Map<String, dynamic>> _postAuthJson({
    required String path,
    required Map<String, dynamic> payload,
    required String actionPrefix,
    required Map<String, dynamic> Function(Map<String, dynamic> body) onSuccess,
    Set<int> successStatusCodes = const {200},
    String unconfiguredMessage = 'Authentication server is not configured.',
  }) async {
    if (authBaseUrl.trim().isEmpty) {
      return {'success': false, 'message': unconfiguredMessage};
    }
    try {
      final uri = Uri.parse('$authBaseUrl$path');
      final headers = _getHeaders();
      final encodedBody = jsonEncode(payload);
      final response = await (testAuthPostOverride != null
              ? testAuthPostOverride!(uri, headers, encodedBody)
              : httpClient.post(uri, headers: headers, body: encodedBody))
          .timeout(_authTimeout);
      if (!successStatusCodes.contains(response.statusCode)) {
        return _httpErrorResult(response, actionPrefix);
      }
      final body = _tryDecodeObject(response.body);
      if (body == null) {
        return {
          'success': false,
          'message': '$actionPrefix Server returned an unexpected response.',
        };
      }
      return onSuccess(body);
    } catch (e) {
      return _exceptionErrorResult(e, actionPrefix);
    }
  }

  @visibleForTesting
  static Future<Map<String, dynamic>> Function(String phone)?
      testInitiatePhoneOverride;

  @visibleForTesting
  static Future<Map<String, dynamic>> Function({
    required String phone,
    required String otp,
  })? testVerifyRegistrationOtpOverride;

  static Future<Map<String, dynamic>> initiatePhoneRegistration(
    String phone, {
    String channel = 'SMS',
  }) async {
    if (testInitiatePhoneOverride != null) {
      return testInitiatePhoneOverride!(phone);
    }
    final normalizedChannel = channel.trim().toUpperCase();
    return _postAuthJson(
      path: '/api/v1/auth/initiate-phone',
      payload: {
        'phone': phone,
        'channel': normalizedChannel.isEmpty ? 'SMS' : normalizedChannel,
      },
      actionPrefix: 'Could not send the verification code.',
      onSuccess: (body) => {
        'success': true,
        'message': body['message'] ?? 'Verification code sent.',
      },
    );
  }

  static Future<Map<String, dynamic>> verifyRegistrationOtp({
    required String phone,
    required String otp,
  }) async {
    if (testVerifyRegistrationOtpOverride != null) {
      return testVerifyRegistrationOtpOverride!(phone: phone, otp: otp);
    }
    return _postAuthJson(
      path: '/api/v1/auth/otp/verify',
      payload: {'identifier': phone, 'otpCode': otp, 'purpose': 'REGISTRATION'},
      actionPrefix: 'Could not verify the code.',
      onSuccess: (body) {
        final data = _responseData(body);
        if (data['verified'] == true) {
          return {'success': true, 'verificationToken': data['verificationToken']};
        }
        return {'success': false, 'message': _errorMessage(body, 200)};
      },
    );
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
    String? documentType,
    String? documentNumber,
    String? documentUrl,
    String? documentBackUrl,
    bool marketingOptIn = false,
  }) async {
    return _postAuthJson(
      path: '/api/v1/auth/personal-details',
      payload: {
        'phone': phone,
        'firstName': firstName,
        'lastName': lastName,
        'email': email.trim().toLowerCase(),
        'password': password,
        'verificationToken': verificationToken,
        if (dateOfBirth != null) 'dateOfBirth': dateOfBirth,
        if (bvnOrNin != null && bvnOrNin.isNotEmpty) 'bvnOrNin': bvnOrNin,
        if (documentType != null && documentType.isNotEmpty)
          'documentType': documentType,
        if (documentNumber != null && documentNumber.isNotEmpty)
          'documentNumber': documentNumber,
        if (documentUrl != null && documentUrl.isNotEmpty)
          'documentUrl': documentUrl,
        if (documentBackUrl != null && documentBackUrl.isNotEmpty)
          'documentBackUrl': documentBackUrl,
        'marketingOptIn': marketingOptIn,
      },
      actionPrefix: 'Could not create your account.',
      successStatusCodes: const {200, 201},
      onSuccess: (body) {
        final data = _responseData(body);
        final token = data['accessToken']?.toString();
        if (token == null || token.isEmpty) {
          return {
            'success': false,
            'message': 'Account was created but the server did not issue a login token.',
          };
        }
        _jwtToken = token;
        _refreshToken = data['refreshToken']?.toString();
        return {'success': true, 'user': data['user'], 'token': token};
      },
    );
  }

  static String _errorMessage(Map<String, dynamic> response, int statusCode) {
    final rawData = response['data'];
    if (response['message']?.toString() == 'Request validation failed' &&
        rawData is Map &&
        rawData.values.isNotEmpty) {
      return rawData.values.first.toString();
    }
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
    final cleanEmail = email.trim();
    return _postAuthJson(
      path: '/api/v1/auth/login',
      payload: {
        'identifier': cleanEmail,
        'loginMethod': loginMethod,
        if (loginMethod == 'PASSWORD') 'password': password,
        if (loginMethod == 'PIN') 'pin': pin,
        'userType': 'CUSTOMER',
        'deviceId': _deviceId,
        'deviceName': 'Tranzfa mobile app',
      },
      actionPrefix: 'Could not reach the authentication service.',
      unconfiguredMessage:
          'Authentication server is not configured. Set AUTH_API_BASE_URL to your Spring backend.',
      onSuccess: (body) {
        final data = _responseData(body);
        final accessToken =
            (data['accessToken'] ?? data['access_token'] ?? data['token'])?.toString();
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
      },
    );
  }

  // ------------------------------------------------------------------
  // 3. FACTOR 2: VERIFY LOGIN OTP (POST /api/v1/auth/otp/verify)
  // ------------------------------------------------------------------
  static Future<Map<String, dynamic>> verifyFactor2Otp({
    required String email,
    required String otp,
  }) async {
    return _postAuthJson(
      path: '/api/v1/auth/otp/verify',
      payload: {
        'identifier': email.trim(),
        'otpCode': otp.trim(),
        'purpose': 'LOGIN_2FA',
        'deviceId': _deviceId,
        'deviceName': 'Tranzfa mobile app',
      },
      actionPrefix: 'Could not verify the code.',
      onSuccess: (body) {
        final data = _responseData(body);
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
      },
    );
  }

  // ------------------------------------------------------------------
  // 4. FACTOR 3: VERIFY TRANSACTION PIN (POST /api/v1/auth/pin/verify)
  // ------------------------------------------------------------------
  static Future<Map<String, dynamic>> verifyFactor3Pin({
    required String pin,
    String userId = '',
  }) async {
    return _postAuthJson(
      path: '/api/v1/auth/pin/verify',
      payload: {'pin': pin, 'userId': userId},
      actionPrefix: 'Could not verify your PIN.',
      onSuccess: (_) => {
        'success': true,
        'message': 'Transaction PIN verified.',
      },
    );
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
      final response = await httpClient.post(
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

  static String get _effectiveServiceBaseUrl =>
      baseUrl.trim().isNotEmpty ? baseUrl.trim() : authBaseUrl.trim();

  static bool get _hasValidLegacyServiceEndpoint =>
      _jwtToken != null &&
      _jwtToken!.isNotEmpty &&
      _effectiveServiceBaseUrl.isNotEmpty &&
      SecurityService.isAllowedEndpointUri(_effectiveServiceBaseUrl);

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
      final response = await httpClient.post(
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
      final response = await httpClient.get(
        Uri.parse('$_effectiveServiceBaseUrl/api/global/dashboard'),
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
      final response = await httpClient.get(
        Uri.parse('$_effectiveServiceBaseUrl/api/global/account'),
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
      final response = await httpClient.get(
        Uri.parse('$_effectiveServiceBaseUrl/api/global/assets'),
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
      final response = await httpClient.post(
        Uri.parse('$_effectiveServiceBaseUrl/api/global/quote'),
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
      final response = await httpClient.post(
        Uri.parse('$_effectiveServiceBaseUrl/api/global/convert'),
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
      final response = await httpClient.post(
        Uri.parse('$_effectiveServiceBaseUrl/api/global/transfer'),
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
      final response = await httpClient.post(
        Uri.parse('$_effectiveServiceBaseUrl/api/global/deposit/address'),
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
      final response = await httpClient.post(
        Uri.parse('$_effectiveServiceBaseUrl/api/global/withdraw'),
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

  static Future<Map<String, dynamic>> executeGlobalOfframp({
    required String sourceAsset,
    required double amount,
    required String pin,
    String settlementTarget = 'WALLET',
    String? destinationBankCode,
    String? destinationBankName,
    String? destinationAccountNumber,
    String? destinationAccountName,
  }) async {
    if (!_hasValidLegacyServiceEndpoint || !SecurityService.isValidPinFormat(pin)) {
      return {'success': false, 'message': 'Authenticated session and valid PIN are required.'};
    }
    try {
      final response = await httpClient.post(
        Uri.parse('$_effectiveServiceBaseUrl/api/v1/global/offramp'),
        headers: _getHeaders(),
        body: jsonEncode({
          'sourceAsset': sourceAsset,
          'amount': amount,
          'pin': pin.trim(),
          'settlementTarget': settlementTarget,
          if (destinationBankCode != null) 'destinationBankCode': destinationBankCode,
          if (destinationBankName != null) 'destinationBankName': destinationBankName,
          if (destinationAccountNumber != null) 'destinationAccountNumber': destinationAccountNumber,
          if (destinationAccountName != null) 'destinationAccountName': destinationAccountName,
        }),
      ).timeout(const Duration(seconds: 10));
      final decoded = _tryDecodeObject(response.body);
      if (decoded != null) return decoded;
      return {'success': false, 'message': 'Unable to complete Naira cash-out (HTTP ${response.statusCode}).'};
    } catch (_) {
      return {'success': false, 'message': 'Unable to complete Naira cash-out right now.'};
    }
  }

  static Future<Map<String, dynamic>> executeCardSpendAuthorization({
    required String merchantName,
    required double amount,
    String fundingAsset = 'USDC',
    String? pin,
  }) async {
    if (!_hasValidLegacyServiceEndpoint) {
      return {'success': false, 'message': 'Authenticated server session is required.'};
    }
    try {
      final response = await httpClient.post(
        Uri.parse('$_effectiveServiceBaseUrl/api/global/cards/spend'),
        headers: _getHeaders(),
        body: jsonEncode({
          'merchantName': merchantName,
          'amount': amount,
          'fundingAsset': fundingAsset,
          if (pin != null && pin.trim().isNotEmpty) 'pin': pin.trim(),
        }),
      ).timeout(const Duration(seconds: 6));
      final decoded = _tryDecodeObject(response.body);
      if (decoded != null) return decoded;
      return {'success': false, 'message': 'Global card authorization failed (HTTP ${response.statusCode}).'};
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
      final response = await httpClient.post(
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
      final response = await httpClient.get(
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
          ? await httpClient.post(
              uri,
              headers: _getHeaders(),
              body: jsonEncode(accountContext),
            ).timeout(const Duration(seconds: 15))
          : await httpClient.get(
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

  static Future<Map<String, dynamic>> generateAiInvoiceDraft({
    required String prompt,
    String? businessName,
  }) async {
    final targetBase = authBaseUrl.trim().isNotEmpty ? authBaseUrl : baseUrl;
    if (_jwtToken == null || targetBase.trim().isEmpty) {
      return {'success': false, 'message': 'AI invoice drafting is unavailable until connected.'};
    }
    try {
      final response = await http
          .post(
            Uri.parse('$targetBase/api/v1/ai/invoice-draft'),
            headers: _getHeaders(),
            body: jsonEncode({
              'prompt': prompt,
              if (businessName != null && businessName.trim().isNotEmpty)
                'businessName': businessName.trim(),
            }),
          )
          .timeout(const Duration(seconds: 35));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return _responseData(_decodeObject(response.body));
      }
    } catch (e) {
      if (kDebugMode) debugPrint('ApiService generateAiInvoiceDraft failed.');
    }
    return {'success': false, 'message': 'Could not generate AI invoice draft.'};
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
      final response = await httpClient.post(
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
    return _postAuthJson(
      path: '/api/v1/auth/resend-otp',
      payload: {
        'identifier': identifier.trim(),
        'purpose': purpose,
        'channel': channel,
      },
      actionPrefix: 'Unable to resend verification code.',
      onSuccess: (body) => {
        'success': true,
        'message': body['message'] ?? 'Code resent.',
      },
    );
  }

  static Future<Map<String, dynamic>> forgotPassword({
    required String identifier,
    String channel = 'SMS',
  }) async {
    return _postAuthJson(
      path: '/api/v1/auth/password/forgot',
      payload: {
        'identifier': identifier.trim(),
        'channel': channel.toUpperCase(),
      },
      actionPrefix: 'Could not send reset code.',
      onSuccess: (body) => {
        'success': true,
        'message': body['message'] ?? 'Verification code dispatched.',
      },
    );
  }

  static Future<Map<String, dynamic>> verifyPasswordResetOtp({
    required String identifier,
    required String otp,
  }) async {
    return _postAuthJson(
      path: '/api/v1/auth/otp/verify',
      payload: {
        'identifier': identifier.trim(),
        'otpCode': otp.trim(),
        'purpose': 'PASSWORD_RESET',
        'deviceId': _deviceId,
      },
      actionPrefix: 'Could not verify code.',
      onSuccess: (body) {
        final data = _responseData(body);
        if (data['verified'] == true) {
          return {
            'success': true,
            'verificationToken': data['verificationToken']?.toString(),
            'message': data['message'] ?? body['message'] ?? 'Verified.',
          };
        }
        return {'success': false, 'message': _errorMessage(body, 200)};
      },
    );
  }

  static Future<Map<String, dynamic>> resetPassword({
    required String identifier,
    required String verificationToken,
    required String newPassword,
    required String confirmPassword,
  }) async {
    return _postAuthJson(
      path: '/api/v1/auth/password/reset',
      payload: {
        'identifier': identifier.trim(),
        'verificationToken': verificationToken,
        'newPassword': newPassword,
        'confirmPassword': confirmPassword,
      },
      actionPrefix: 'Could not reset password.',
      onSuccess: (body) => {
        'success': true,
        'message': body['message'] ?? 'Password reset successfully.',
      },
    );
  }

  static Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    if (_jwtToken == null) {
      return {'success': false, 'message': 'Signed-in session is required.'};
    }
    return _postAuthJson(
      path: '/api/v1/auth/password/change',
      payload: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
        'confirmPassword': confirmPassword,
      },
      actionPrefix: 'Could not change password.',
      onSuccess: (body) => {
        'success': true,
        'message': body['message'] ?? 'Password updated.',
      },
    );
  }

  static Future<Map<String, dynamic>> setTransactionPin({
    required String pin,
    required String confirmPin,
  }) async {
    if (!hasAuthBackend || _jwtToken == null) {
      return {'success': false, 'message': 'Signed-in session is required.'};
    }
    try {
      final uri = Uri.parse('$authBaseUrl/api/v1/auth/pin/set');
      final headers = _getHeaders();
      final encodedBody = jsonEncode({'pin': pin, 'confirmPin': confirmPin});
      final response = await (testAuthPostOverride != null
              ? testAuthPostOverride!(uri, headers, encodedBody)
              : httpClient.post(uri, headers: headers, body: encodedBody))
          .timeout(_authTimeout);
      final body = _decodeObject(response.body);
      if (response.statusCode == 200) {
        return {'success': true, 'message': body['message'] ?? 'Transaction PIN updated.'};
      }
      return {'success': false, 'message': _errorMessage(body, response.statusCode)};
    } catch (_) {
      return {'success': false, 'message': 'Could not update transaction PIN.'};
    }
  }

  static Future<Map<String, dynamic>> uploadKycDocument({
    required String documentType,
    required String documentNumber,
    required String documentUrl,
    String? documentBackUrl,
    String? bvnOrNin,
    String? dateOfBirth,
  }) async {
    if (!hasAuthBackend || _jwtToken == null) {
      return {
        'success': false,
        'message': 'Sign in with a live account before uploading KYC documents.',
      };
    }
    return _postAuthJson(
      path: '/api/v1/auth/upload-document',
      payload: {
        'documentType': documentType,
        'documentNumber': documentNumber.trim(),
        'documentUrl': documentUrl,
        if (documentBackUrl != null && documentBackUrl.isNotEmpty)
          'documentBackUrl': documentBackUrl,
        if (bvnOrNin != null && bvnOrNin.trim().isNotEmpty)
          'bvnOrNin': bvnOrNin.trim(),
        if (dateOfBirth != null && dateOfBirth.trim().isNotEmpty)
          'dateOfBirth': dateOfBirth.trim(),
      },
      actionPrefix: 'Could not upload KYC document.',
      onSuccess: (body) => {
        'success': true,
        'profile': _responseData(body),
        'message': body['message'] ?? 'Document uploaded for verification.',
      },
    );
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
      final response = await httpClient.patch(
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
      final response = await httpClient.post(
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
      final existingDevices = await listPasskeyDevices();
      for (final d in existingDevices) {
        if (d['revokedAt'] == null &&
            d['deviceId']?.toString() == _deviceId &&
            (d['credentialId']?.toString().isNotEmpty ?? false)) {
          await SecureVaultService.setCredentialId(d['credentialId'].toString());
          return {'success': true, 'device': d, 'alreadyRegistered': true};
        }
      }

      final challengeRes = await httpClient.post(
        Uri.parse('$authBaseUrl/api/v1/auth/passkey/register-challenge'),
        headers: _getHeaders(),
      ).timeout(_authTimeout);
      final challengeBody = _tryDecodeObject(challengeRes.body);
      if (challengeRes.statusCode != 200 || challengeBody == null) {
        return _httpErrorResult(challengeRes, 'Could not start biometric registration.');
      }
      final challengeData = _responseData(challengeBody);
      final challenge = challengeData['challenge']?.toString() ?? '';

      String credId = SecureVaultService.credentialId;
      for (int attempt = 0; attempt < 2; attempt++) {
        final registerRes = await httpClient.post(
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
        ).timeout(_authTimeout);
        final regBody = _tryDecodeObject(registerRes.body);
        if ((registerRes.statusCode == 200 || registerRes.statusCode == 201) &&
            regBody != null) {
          await SecureVaultService.setCredentialId(credId);
          return {'success': true, 'device': _responseData(regBody)};
        }
        if (registerRes.statusCode == 409 && attempt == 0) {
          credId =
              'pk_${_deviceId.substring(0, 8)}_${SecurityService.generateSecureHex(4)}';
          continue;
        }
        return _httpErrorResult(registerRes, 'Could not register biometric passkey.');
      }
      return {'success': false, 'message': 'Could not register biometric passkey.'};
    } catch (e) {
      return _exceptionErrorResult(e, 'Could not register biometric passkey.');
    }
  }

  static Future<List<Map<String, dynamic>>> listPasskeyDevices() async {
    if (!hasAuthBackend || _jwtToken == null) return const [];
    try {
      final res = await httpClient.get(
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
    const actionPrefix = 'Biometric passkey sign-in failed.';
    try {
      final cleanId = identifier.trim();
      final chalRes = await httpClient.post(
        Uri.parse('$authBaseUrl/api/v1/auth/passkey/login-challenge?identifier=${Uri.encodeQueryComponent(cleanId)}'),
        headers: _getHeaders(),
      ).timeout(_authTimeout);
      final chalBody = _tryDecodeObject(chalRes.body);
      if (chalRes.statusCode != 200 || chalBody == null) {
        return _httpErrorResult(chalRes, actionPrefix);
      }
      final chalData = _responseData(chalBody);
      final challenge = chalData['challenge']?.toString() ?? '';
      final credId = SecureVaultService.credentialId;
      final loginRes = await httpClient.post(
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
      ).timeout(_authTimeout);
      if (loginRes.statusCode != 200) {
        return _httpErrorResult(loginRes, actionPrefix);
      }
      final body = _tryDecodeObject(loginRes.body);
      if (body == null) {
        return {'success': false, 'message': '$actionPrefix Server returned an unexpected response.'};
      }
      final data = _responseData(body);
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
      return {'success': false, 'message': _errorMessage(body, loginRes.statusCode)};
    } catch (e) {
      return _exceptionErrorResult(e, actionPrefix);
    }
  }

  // ------------------------------------------------------------------
  // 10. GOV, TAX & COLLECTIONS API (/api/v1/collections)
  // ------------------------------------------------------------------
  static Future<Map<String, dynamic>> validateCollectionReference({
    required String groupCode,
    required String billerCode,
    required String reference,
  }) async {
    if (!hasLiveSession) {
      return {'valid': true, 'customerName': 'Demo Payer ($reference)'};
    }
    try {
      final response = await httpClient.post(
        Uri.parse('$authBaseUrl/api/v1/collections/validate'),
        headers: _getHeaders(),
        body: jsonEncode({
          'groupCode': groupCode,
          'billerCode': billerCode,
          'reference': reference.trim(),
        }),
      ).timeout(const Duration(seconds: 12));
      if (response.statusCode == 200) {
        final decoded = _tryDecodeObject(response.body);
        if (decoded != null) return _responseData(decoded);
      }
      return _httpErrorResult(response, 'Reference verification failed.');
    } catch (e) {
      return _exceptionErrorResult(e, 'Reference verification failed.');
    }
  }

  static Future<Map<String, dynamic>> payCollection({
    required String groupCode,
    required String billerCode,
    required String billerName,
    required String reference,
    required double amount,
    String? customerName,
    String? idempotencyKey,
  }) async {
    if (!hasLiveSession) {
      return {'success': false, 'message': 'Authenticated session required for collections.'};
    }
    final idem = idempotencyKey ?? SecurityService.generateIdempotencyKey('COL');
    try {
      final response = await httpClient.post(
        Uri.parse('$authBaseUrl/api/v1/collections/pay'),
        headers: _getHeaders(),
        body: jsonEncode({
          'groupCode': groupCode,
          'billerCode': billerCode,
          'billerName': billerName,
          'reference': reference.trim(),
          'customerName': customerName,
          'amount': amount,
          'idempotencyKey': idem,
        }),
      ).timeout(const Duration(seconds: 20));
      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = _tryDecodeObject(response.body);
        if (decoded != null) {
          return _responseData(decoded);
        }
      }
      return _httpErrorResult(response, 'Collection payment failed.');
    } catch (e) {
      return _exceptionErrorResult(e, 'Collection payment failed.');
    }
  }

  static Future<List<Map<String, dynamic>>> fetchCollectionHistory() async {
    if (!hasLiveSession) return const [];
    try {
      final response = await httpClient.get(
        Uri.parse('$authBaseUrl/api/v1/collections/history'),
        headers: _getHeaders(),
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final decoded = _decodeObject(response.body);
        final data = decoded['data'];
        if (data is List) return data.whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {}
    return const [];
  }

  // ------------------------------------------------------------------
  // 11. DISPUTES, SUPPORT DESK & PUSH STATUS API
  // ------------------------------------------------------------------
  static Future<Map<String, dynamic>> createDisputeTicket({
    required String reference,
    required String category,
    required String description,
    required double amount,
    String currency = 'NGN',
  }) async {
    if (!hasLiveSession) {
      return {'success': false, 'message': 'Sign in to log a server dispute ticket.'};
    }
    try {
      final response = await httpClient.post(
        Uri.parse('$authBaseUrl/api/v1/disputes'),
        headers: _getHeaders(),
        body: jsonEncode({
          'reference': reference.trim(),
          'category': category.trim(),
          'description': description.trim(),
          'amount': amount,
          'currency': currency,
        }),
      ).timeout(const Duration(seconds: 12));
      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = _tryDecodeObject(response.body);
        if (decoded != null) {
          return {'success': true, 'ticket': _responseData(decoded)};
        }
      }
      return _httpErrorResult(response, 'Could not submit dispute.');
    } catch (e) {
      return _exceptionErrorResult(e, 'Could not submit dispute.');
    }
  }

  static Future<List<Map<String, dynamic>>> listDisputeTickets() async {
    if (!hasLiveSession) return const [];
    try {
      final response = await httpClient.get(
        Uri.parse('$authBaseUrl/api/v1/disputes'),
        headers: _getHeaders(),
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final decoded = _decodeObject(response.body);
        final data = decoded['data'];
        if (data is List) return data.whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {}
    return const [];
  }

  static Future<Map<String, dynamic>> submitSupportTicket({
    required String category,
    required String subject,
    required String messageBody,
    String recipientEmail = 'support@tranzfa.ng',
  }) async {
    if (!hasLiveSession) {
      return {'success': false, 'message': 'Sign in to send support ticket.'};
    }
    try {
      final response = await httpClient.post(
        Uri.parse('$authBaseUrl/api/v1/support/tickets'),
        headers: _getHeaders(),
        body: jsonEncode({
          'category': category,
          'subject': subject.trim(),
          'messageBody': messageBody.trim(),
          'recipientEmail': recipientEmail,
        }),
      ).timeout(const Duration(seconds: 12));
      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = _tryDecodeObject(response.body);
        if (decoded != null) {
          return {'success': true, 'ticket': _responseData(decoded)};
        }
      }
      return _httpErrorResult(response, 'Could not send support ticket.');
    } catch (e) {
      return _exceptionErrorResult(e, 'Could not send support ticket.');
    }
  }

  static Future<List<Map<String, dynamic>>> listSupportTickets() async {
    if (!hasLiveSession) return const [];
    try {
      final response = await httpClient.get(
        Uri.parse('$authBaseUrl/api/v1/support/tickets'),
        headers: _getHeaders(),
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final decoded = _decodeObject(response.body);
        final data = decoded['data'];
        if (data is List) return data.whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {}
    return const [];
  }

  static Future<Map<String, dynamic>> startSupportCall({
    String queueName = 'GENERAL_SUPPORT',
    String channel = 'IN_APP_VOICE',
  }) async {
    if (!hasLiveSession) return {};
    try {
      final response = await httpClient.post(
        Uri.parse('$authBaseUrl/api/v1/support/calls/start'),
        headers: _getHeaders(),
        body: jsonEncode({'queueName': queueName, 'channel': channel}),
      ).timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final decoded = _tryDecodeObject(response.body);
        if (decoded != null) return _responseData(decoded);
      }
    } catch (_) {}
    return {};
  }

  static Future<void> endSupportCall({
    required String callReference,
    required int durationSeconds,
    String? notes,
  }) async {
    if (!hasLiveSession || callReference.trim().isEmpty) return;
    try {
      await httpClient.patch(
        Uri.parse('$authBaseUrl/api/v1/support/calls/${Uri.encodeComponent(callReference)}/end'),
        headers: _getHeaders(),
        body: jsonEncode({
          'durationSeconds': durationSeconds,
          if (notes != null) 'notes': notes,
        }),
      ).timeout(const Duration(seconds: 6));
    } catch (_) {}
  }

  static Future<Map<String, dynamic>> requestSupportCallback({
    String? callbackPhone,
    String? reason,
  }) async {
    if (!hasLiveSession) {
      return {'success': false, 'message': 'Sign in to schedule an agent callback.'};
    }
    try {
      final response = await httpClient.post(
        Uri.parse('$authBaseUrl/api/v1/support/calls/callback'),
        headers: _getHeaders(),
        body: jsonEncode({
          if (callbackPhone != null) 'callbackPhone': callbackPhone,
          if (reason != null) 'reason': reason,
        }),
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final decoded = _tryDecodeObject(response.body);
        if (decoded != null) return {'success': true, 'data': _responseData(decoded)};
      }
      return _httpErrorResult(response, 'Callback request failed.');
    } catch (e) {
      return _exceptionErrorResult(e, 'Callback request failed.');
    }
  }

  static Future<Map<String, dynamic>> getPushDeliveryStatus() async {
    if (!hasLiveSession) return {};
    try {
      final res = await httpClient.get(
        Uri.parse('$authBaseUrl/api/v1/notifications/devices/status'),
        headers: _getHeaders(),
      ).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        return _decodeObject(res.body);
      }
    } catch (_) {}
    return {};
  }

  static Future<Map<String, dynamic>> sendTestPushNotification() async {
    if (!hasLiveSession) return {};
    try {
      final res = await httpClient.post(
        Uri.parse('$authBaseUrl/api/v1/notifications/devices/test'),
        headers: _getHeaders(),
      ).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        return _decodeObject(res.body);
      }
    } catch (_) {}
    return {};
  }

  // ------------------------------------------------------------------
  // 12. UNIFIED TRANSACTIONS & ACTIVITY FEED (/api/v1/transactions)
  // ------------------------------------------------------------------
  static Future<List<Map<String, dynamic>>> fetchTransactions() async {
    if (!_hasValidLegacyServiceEndpoint) return const [];
    try {
      final response = await httpClient.get(
        Uri.parse('$_effectiveServiceBaseUrl/api/v1/transactions'),
        headers: _getHeaders(),
      ).timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final decoded = _tryDecodeObject(response.body);
        final list = decoded?['transactions'];
        if (list is List) {
          return list.whereType<Map<String, dynamic>>().toList();
        }
      }
    } catch (_) {
      if (kDebugMode) debugPrint('ApiService fetchTransactions failed.');
    }
    return const [];
  }

  static Future<void> recordServerActivity({
    required String reference,
    required String title,
    String subtitle = '',
    String category = 'INVOICE',
    String currency = 'NGN',
    double amount = 0.0,
    String status = 'PENDING',
    String recipientName = '',
  }) async {
    if (!_hasValidLegacyServiceEndpoint) return;
    try {
      await httpClient.post(
        Uri.parse('$_effectiveServiceBaseUrl/api/v1/transactions/activity'),
        headers: _getHeaders(),
        body: jsonEncode({
          'reference': reference,
          'title': title,
          'subtitle': subtitle,
          'category': category,
          'currency': currency,
          'amount': amount,
          'status': status,
          'recipientName': recipientName,
        }),
      ).timeout(const Duration(seconds: 6));
    } catch (_) {}
  }
}

