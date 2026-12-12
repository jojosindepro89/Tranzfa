import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class BiometricService {
  static const MethodChannel _channel =
      MethodChannel('com.tranzfa.app/biometrics');

  @visibleForTesting
  static Future<bool> Function(String reason)? testAuthenticateOverride;

  @visibleForTesting
  static Future<bool> Function()? testCanAuthenticateOverride;

  static Future<bool> canAuthenticate() async {
    if (testCanAuthenticateOverride != null) {
      return testCanAuthenticateOverride!();
    }
    if (testAuthenticateOverride != null) {
      return true;
    }
    try {
      final result = await _channel.invokeMethod<bool>('canAuthenticate');
      return result == true;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticate({
    String reason = 'Verify your biometrics to continue in Tranzfa',
    void Function(bool suppress)? setLifecycleSuppress,
  }) async {
    if (testAuthenticateOverride != null) {
      return testAuthenticateOverride!(reason);
    }
    setLifecycleSuppress?.call(true);
    try {
      final verified = await _channel.invokeMethod<bool>(
        'authenticate',
        {'reason': reason},
      );
      return verified == true;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    } finally {
      setLifecycleSuppress?.call(false);
    }
  }
}
