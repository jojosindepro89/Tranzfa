import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'SecurityService.dart';

/// Persists recognized device identity and KeyStore-encrypted account credentials
/// across app restarts, with clean in-memory fallback for headless tests.
class SecureVaultService {
  static const MethodChannel _channel =
      MethodChannel('com.tranzfa.app/secure_vault');

  @visibleForTesting
  static bool useInMemoryOnlyForTest = false;

  static bool get _skipNativeChannel =>
      useInMemoryOnlyForTest ||
      (!kIsWeb && Platform.environment['FLUTTER_TEST'] == 'true');

  static bool _initialized = false;
  static String _deviceId = '';
  static String _credentialId = '';
  static bool _hasAccount = false;
  static String _savedIdentifier = '';
  static String _savedFullName = '';
  static String _savedPassword = '';
  static bool _biometricsEnabled = true;
  static bool _isPinSet = false;

  static String get deviceId {
    if (_deviceId.isEmpty) {
      _deviceId = SecurityService.generateSecureHex(16);
    }
    return _deviceId;
  }

  static String get credentialId {
    if (_credentialId.isEmpty) {
      _credentialId = 'pk_${deviceId.substring(0, 12)}';
    }
    return _credentialId;
  }

  static bool get hasAccount => _hasAccount;
  static String get savedIdentifier => _savedIdentifier;
  static String get savedFullName => _savedFullName;
  static String get savedPassword => _savedPassword;
  static bool get hasSavedPassword => _savedPassword.isNotEmpty;
  static bool get biometricsEnabled => _biometricsEnabled;
  static bool get isPinSet => _isPinSet;

  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    if (!_skipNativeChannel) {
      try {
        final raw = await _channel.invokeMapMethod<String, dynamic>('readAll');
        if (raw != null) {
          final storedDeviceId = raw['deviceId']?.toString().trim() ?? '';
          if (storedDeviceId.length >= 16) {
            _deviceId = storedDeviceId;
          } else {
            _deviceId = SecurityService.generateSecureHex(16);
            await _write({'deviceId': _deviceId});
          }
          final storedCredId = raw['credentialId']?.toString().trim() ?? '';
          _credentialId = storedCredId.isNotEmpty
              ? storedCredId
              : 'pk_${_deviceId.substring(0, 12)}';
          _hasAccount = raw['hasAccount'] == true;
          _savedIdentifier = raw['savedIdentifier']?.toString() ?? '';
          _savedFullName = raw['savedFullName']?.toString() ?? '';
          _savedPassword = raw['savedPassword']?.toString() ?? '';
          _biometricsEnabled = raw['biometricsEnabled'] != false;
          _isPinSet = raw['isPinSet'] == true;
          return;
        }
      } on MissingPluginException {
        // Headless tests / platforms without native MethodChannel use in-memory defaults.
      } catch (_) {
        // Fall back to safe defaults if keystore is unavailable.
      }
    }
    if (_deviceId.isEmpty) {
      _deviceId = SecurityService.generateSecureHex(16);
    }
    if (_credentialId.isEmpty) {
      _credentialId = 'pk_${_deviceId.substring(0, 12)}';
    }
  }

  static Future<void> saveRegisteredAccount({
    required String identifier,
    required String fullName,
    String? password,
    bool biometricsEnabled = true,
    bool? isPinSet,
  }) async {
    final cleanId = identifier.trim();
    final cleanName = fullName.trim();
    if (cleanId.isEmpty) return;

    _hasAccount = true;
    _savedIdentifier = cleanId;
    if (cleanName.isNotEmpty) _savedFullName = cleanName;
    if (password != null && password.isNotEmpty) {
      _savedPassword = password;
    }
    _biometricsEnabled = biometricsEnabled;
    if (isPinSet != null) _isPinSet = isPinSet;

    await _write({
      'deviceId': deviceId,
      'credentialId': credentialId,
      'hasAccount': true,
      'savedIdentifier': _savedIdentifier,
      'savedFullName': _savedFullName,
      if (password != null && password.isNotEmpty) 'savedPassword': password,
      'biometricsEnabled': _biometricsEnabled,
      'isPinSet': _isPinSet,
    });
  }

  static Future<void> setCredentialId(String nextCredentialId) async {
    final clean = nextCredentialId.trim();
    if (clean.isEmpty) return;
    _credentialId = clean;
    await _write({'credentialId': clean});
  }

  static Future<void> setBiometricsEnabled(bool enabled) async {
    _biometricsEnabled = enabled;
    await _write({'biometricsEnabled': enabled});
  }

  static Future<void> setPinSet(bool value) async {
    _isPinSet = value;
    await _write({'isPinSet': value});
  }

  static Future<void> updateSavedPassword(String password) async {
    if (password.isEmpty) return;
    _savedPassword = password;
    await _write({'savedPassword': password});
  }

  static Future<void> clearSavedAccount() async {
    _hasAccount = false;
    _savedIdentifier = '';
    _savedFullName = '';
    _savedPassword = '';
    _isPinSet = false;
    if (_skipNativeChannel) return;
    try {
      await _channel.invokeMethod('clearAccount');
    } on MissingPluginException {
      // Ignored in tests.
    } catch (_) {}
  }

  static Future<void> _write(Map<String, dynamic> values) async {
    if (_skipNativeChannel) return;
    try {
      await _channel.invokeMethod('write', values);
    } on MissingPluginException {
      // Ignored in tests.
    } catch (_) {}
  }

  @visibleForTesting
  static void resetForTest() {
    _initialized = false;
    _deviceId = '';
    _credentialId = '';
    _hasAccount = false;
    _savedIdentifier = '';
    _savedFullName = '';
    _savedPassword = '';
    _biometricsEnabled = true;
    _isPinSet = false;
  }
}
