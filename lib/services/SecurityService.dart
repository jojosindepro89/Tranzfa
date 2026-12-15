import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';

/// Tracks failed authentication/PIN/OTP attempts and enforces lockout cooldowns.
class AuthRateLimiter {
  final int maxAttempts;
  final Duration baseCooldown;
  final Duration maxCooldown;

  int _failedAttempts = 0;
  DateTime? _lockedUntil;
  final DateTime Function() _now;

  AuthRateLimiter({
    this.maxAttempts = 5,
    this.baseCooldown = const Duration(seconds: 30),
    this.maxCooldown = const Duration(minutes: 5),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  int get failedAttempts => _failedAttempts;

  bool get isLocked => remainingCooldown() > Duration.zero;

  Duration remainingCooldown() {
    final until = _lockedUntil;
    if (until == null) return Duration.zero;
    final diff = until.difference(_now());
    if (diff <= Duration.zero) {
      _lockedUntil = null;
      return Duration.zero;
    }
    return diff;
  }

  /// Records a failed attempt and returns the active cooldown (if locked).
  Duration recordFailure() {
    _failedAttempts += 1;
    if (_failedAttempts >= maxAttempts) {
      final multiplier = 1 << (_failedAttempts - maxAttempts).clamp(0, 4);
      final seconds = (baseCooldown.inSeconds * multiplier)
          .clamp(baseCooldown.inSeconds, maxCooldown.inSeconds);
      final duration = Duration(seconds: seconds);
      _lockedUntil = _now().add(duration);
      return duration;
    }
    return Duration.zero;
  }

  void recordSuccess() {
    _failedAttempts = 0;
    _lockedUntil = null;
  }

  void reset() => recordSuccess();
}

/// Centralized cybersecurity utilities: pure-Dart SHA-256 hashing, CSPRNG salts/tokens,
/// constant-time secret comparison, HTTPS enforcement, input sanitization, and PIN/password policies.
class SecurityService {
  static final Random _secureRandom = Random.secure();

  static const Set<String> _weakPins = {
    '0000',
    '1111',
    '2222',
    '3333',
    '4444',
    '5555',
    '6666',
    '7777',
    '8888',
    '9999',
    '0123',
    '1234',
    '2345',
    '3456',
    '4567',
    '5678',
    '6789',
    '9876',
    '8765',
    '7654',
    '6543',
    '5432',
    '4321',
    '3210',
    '1212',
    '1122',
    '2000',
    '1990',
    '2580',
    '0852',
  };

  static const List<int> _sha256K = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
    0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
    0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
    0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
    0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
    0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];

  static int _rotr(int x, int n) =>
      ((x & 0xffffffff) >>> n) | ((x << (32 - n)) & 0xffffffff);

  /// Computes standard FIPS 180-4 SHA-256 digest bytes for [input].
  static Uint8List sha256Bytes(List<int> input) {
    final length = input.length;
    final bitLength = length * 8;
    final padLen = ((length + 9 + 63) ~/ 64) * 64;
    final padded = Uint8List(padLen);
    padded.setRange(0, length, input);
    padded[length] = 0x80;

    final data = ByteData.view(padded.buffer);
    data.setUint32(padLen - 8, (bitLength ~/ 0x100000000) & 0xffffffff);
    data.setUint32(padLen - 4, bitLength & 0xffffffff);

    int h0 = 0x6a09e667;
    int h1 = 0xbb67ae85;
    int h2 = 0x3c6ef372;
    int h3 = 0xa54ff53a;
    int h4 = 0x510e527f;
    int h5 = 0x9b05688c;
    int h6 = 0x1f83d9ab;
    int h7 = 0x5be0cd19;

    final w = Uint32List(64);
    for (int offset = 0; offset < padLen; offset += 64) {
      for (int i = 0; i < 16; i++) {
        w[i] = data.getUint32(offset + (i * 4));
      }
      for (int i = 16; i < 64; i++) {
        final s0 = _rotr(w[i - 15], 7) ^ _rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
        final s1 = _rotr(w[i - 2], 17) ^ _rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
      }

      int a = h0;
      int b = h1;
      int c = h2;
      int d = h3;
      int e = h4;
      int f = h5;
      int g = h6;
      int h = h7;

      for (int i = 0; i < 64; i++) {
        final s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
        final ch = (e & f) ^ ((~e & 0xffffffff) & g);
        final temp1 = (h + s1 + ch + _sha256K[i] + w[i]) & 0xffffffff;
        final s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & 0xffffffff;

        h = g;
        g = f;
        f = e;
        e = (d + temp1) & 0xffffffff;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & 0xffffffff;
      }

      h0 = (h0 + a) & 0xffffffff;
      h1 = (h1 + b) & 0xffffffff;
      h2 = (h2 + c) & 0xffffffff;
      h3 = (h3 + d) & 0xffffffff;
      h4 = (h4 + e) & 0xffffffff;
      h5 = (h5 + f) & 0xffffffff;
      h6 = (h6 + g) & 0xffffffff;
      h7 = (h7 + h) & 0xffffffff;
    }

    final out = Uint8List(32);
    final outData = ByteData.view(out.buffer);
    outData.setUint32(0, h0);
    outData.setUint32(4, h1);
    outData.setUint32(8, h2);
    outData.setUint32(12, h3);
    outData.setUint32(16, h4);
    outData.setUint32(20, h5);
    outData.setUint32(24, h6);
    outData.setUint32(28, h7);
    return out;
  }

  static String sha256Hex(List<int> input) {
    final digest = sha256Bytes(input);
    final sb = StringBuffer();
    for (final byte in digest) {
      sb.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  /// Generates a cryptographically secure random hex token.
  static String generateSecureHex([int byteLength = 16]) {
    final sb = StringBuffer();
    for (int i = 0; i < byteLength; i++) {
      sb.write(_secureRandom.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  /// Generates a cryptographically secure random UUID v4 string.
  static String generateUuidV4() {
    final bytes = List<int>.generate(16, (_) => _secureRandom.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hexByte(int b) => b.toRadixString(16).padLeft(2, '0');
    final hex = bytes.map(hexByte).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20, 32)}';
  }

  /// Generates a high-entropy CSPRNG idempotency key for financial mutations.
  static String generateIdempotencyKey([String prefix = 'trz']) {
    final cleanPrefix = prefix.replaceAll(RegExp(r'[^a-zA-Z0-9-]'), '');
    return '${cleanPrefix.isEmpty ? 'trz' : cleanPrefix}-${generateSecureHex(12)}';
  }

  /// Derives an iterated salted SHA-256 verifier for in-memory secret comparison.
  static String hashSecret(
    String secret,
    String salt, {
    int iterations = 1000,
  }) {
    var current = sha256Bytes(utf8.encode('$salt:$secret'));
    final saltBytes = utf8.encode(salt);
    for (int i = 1; i < iterations; i++) {
      final combined = Uint8List(saltBytes.length + current.length);
      combined.setRange(0, saltBytes.length, saltBytes);
      combined.setRange(saltBytes.length, combined.length, current);
      current = sha256Bytes(combined);
    }
    final sb = StringBuffer();
    for (final byte in current) {
      sb.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  /// Constant-time comparison preventing timing side-channels.
  static bool constantTimeEquals(String a, String b) {
    final bytesA = utf8.encode(a);
    final bytesB = utf8.encode(b);
    final maxLen = bytesA.length > bytesB.length ? bytesA.length : bytesB.length;
    int diff = bytesA.length ^ bytesB.length;
    for (int i = 0; i < maxLen; i++) {
      final byteA = i < bytesA.length ? bytesA[i] : 0;
      final byteB = i < bytesB.length ? bytesB[i] : 0;
      diff |= byteA ^ byteB;
    }
    return diff == 0;
  }

  static bool verifySecret(String candidate, String salt, String expectedHash) {
    final hashed = hashSecret(candidate, salt);
    return constantTimeEquals(hashed, expectedHash);
  }

  /// Validates that external endpoints use TLS (`https://`) and carry no embedded credentials.
  static bool isAllowedEndpointUri(
    String rawUrl, {
    bool allowLoopback = kDebugMode,
  }) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return true;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.host.trim().isEmpty) return false;
    if (uri.userInfo.isNotEmpty) return false;
    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'https') return true;
    if (scheme == 'http' && allowLoopback) {
      final host = uri.host.toLowerCase();
      return host == 'localhost' ||
          host == '127.0.0.1' ||
          host == '::1' ||
          host == '10.0.2.2';
    }
    return false;
  }

  /// Returns true if [pin] is not 4 digits or matches weak/sequential PIN patterns.
  static bool isWeakPin(String pin) {
    final trimmed = pin.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(trimmed)) return true;
    if (_weakPins.contains(trimmed)) return true;
    if (trimmed.split('').toSet().length == 1) return true;
    return false;
  }

  static bool isValidPinFormat(String pin) =>
      RegExp(r'^\d{4}$').hasMatch(pin.trim());

  /// Enforces strong banking password complexity (>= 8 chars, upper, lower, digit).
  static String? passwordPolicyError(String password) {
    if (password.length < 8) {
      return 'Password must be at least 8 characters.';
    }
    if (password.length > 128) {
      return 'Password must not exceed 128 characters.';
    }
    if (RegExp(r'[\x00-\x1F\x7F]').hasMatch(password)) {
      return 'Password contains unsupported control characters.';
    }
    if (!RegExp(r'[A-Z]').hasMatch(password) ||
        !RegExp(r'[a-z]').hasMatch(password) ||
        !RegExp(r'\d').hasMatch(password)) {
      return 'Use uppercase, lowercase letters, and at least one number.';
    }
    return null;
  }

  static bool isValidAccountNumber(String input) =>
      RegExp(r'^\d{10}$').hasMatch(input.trim());

  static bool isValidEmail(String input) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(input.trim());

  static bool isValidNigerianPhone(String input) {
    final cleaned = input.replaceAll(RegExp(r'[\s\-()]'), '');
    return RegExp(r'^(\+234|0)[789]\d{9}$').hasMatch(cleaned);
  }

  /// Strips unsafe control characters and clamps free-text input length.
  static String sanitizeTextInput(
    String input, {
    int maxLength = 120,
    bool preserveNewlines = false,
  }) {
    var cleaned = preserveNewlines
        ? input.replaceAll(RegExp(r'[\x00-\x09\x0B-\x1F\x7F]'), '')
        : input.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ');
    cleaned = cleaned.trim();
    if (cleaned.length > maxLength) {
      cleaned = cleaned.substring(0, maxLength);
    }
    return cleaned;
  }

  /// Masks sensitive strings leaving only [visibleTail] characters unmasked.
  static String maskIdentifier(String value, {int visibleTail = 4}) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.length <= visibleTail) return '••••';
    return '••••${trimmed.substring(trimmed.length - visibleTail)}';
  }

  /// Derives a cryptographic 6-digit RFC-6238 style time-based OTP over SHA-256.
  static String generateTotp6(String secretSalt, {DateTime? now}) {
    final epochSlice =
        (now ?? DateTime.now()).millisecondsSinceEpoch ~/ 30000;
    final digest = sha256Bytes(utf8.encode('$secretSalt:totp:$epochSlice'));
    final offset = digest[digest.length - 1] & 0x0f;
    final binary = ((digest[offset] & 0x7f) << 24) |
        ((digest[offset + 1] & 0xff) << 16) |
        ((digest[offset + 2] & 0xff) << 8) |
        (digest[offset + 3] & 0xff);
    return (binary % 1000000).toString().padLeft(6, '0');
  }
}
