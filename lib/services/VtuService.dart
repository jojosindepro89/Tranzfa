import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'ApiService.dart';
import 'SecurityService.dart';

/// Categories supported by VTU API
enum VtuCategory { airtime, data, electricity, cableTv }

/// VTU Provider Item (e.g. MTN, IKEDC, DSTV)
class VtuProvider {
  final String id;
  final String name;
  final String code;
  final String iconAsset;
  final VtuCategory category;

  VtuProvider({
    required this.id,
    required this.name,
    required this.code,
    required this.iconAsset,
    required this.category,
  });

  static String deriveSlug(String name) {
    final lower = name.trim().toLowerCase();
    if (lower.contains('mtn')) return 'mtn';
    if (lower.contains('airtel')) return 'airtel';
    if (lower.contains('glo')) return 'glo';
    if (lower.contains('t2mobile') ||
        lower.contains('9mobile') ||
        lower.contains('etisalat')) {
      return '9mobile';
    }
    if (lower.contains('dstv')) return 'dstv';
    if (lower.contains('gotv')) return 'gotv';
    if (lower.contains('startimes')) return 'startimes';
    if (lower.contains('showmax')) return 'showmax';
    return lower.replaceAll(RegExp(r'[^a-z0-9_-]'), '');
  }

  static String _extractLogoUrl(Map<String, dynamic> json) {
    const keys = [
      'iconAsset',
      'logo',
      'logo_url',
      'logoUrl',
      'image',
      'image_url',
      'imageUrl',
      'icon',
      'icon_url',
      'iconUrl',
      'provider_logo',
    ];
    for (final key in keys) {
      final raw = json[key]?.toString().trim() ?? '';
      if (raw.isNotEmpty && raw.toLowerCase() != 'null') {
        return raw;
      }
    }
    return '';
  }

  factory VtuProvider.fromJson(
    Map<String, dynamic> json, {
    VtuCategory? fallbackCategory,
  }) {
    final rawCategory = json['category']?.toString().toLowerCase() ?? '';
    final parsedCategory = VtuCategory.values.firstWhere(
      (c) => c.name.toLowerCase() == rawCategory,
      orElse: () => fallbackCategory ?? VtuCategory.airtime,
    );
    final rawName =
        (json['label'] ?? json['name'] ?? json['fullName'])?.toString().trim() ??
            '';
    final explicitCode =
        (json['slug'] ?? json['code'] ?? json['provider_id'])?.toString().trim() ??
            '';
    final code = explicitCode.isNotEmpty ? explicitCode : deriveSlug(rawName);
    return VtuProvider(
      id: (json['id'] ?? json['slug'] ?? json['code'] ?? code).toString(),
      name: rawName,
      code: code,
      iconAsset: _extractLogoUrl(json),
      category: parsedCategory,
    );
  }
}

/// Data Bundle / TV Plan package model
class VtuPackage {
  final String planId;
  final String name;
  final double price;
  final String validity;

  VtuPackage({
    required this.planId,
    required this.name,
    required this.price,
    required this.validity,
  });

  factory VtuPackage.fromJson(Map<String, dynamic> json) {
    final rawPrice = json['amount'] ?? json['price'];
    final parsedPrice = rawPrice is num
        ? rawPrice.toDouble()
        : (double.tryParse(rawPrice?.toString() ?? '') ?? 0.0);
    final rawValidity = json['validity']?.toString().trim() ?? '';
    final duration = json['duration']?.toString().trim() ?? '';
    final validity = rawValidity.isNotEmpty
        ? rawValidity
        : (duration.isNotEmpty
            ? (duration == '1' ? '1 Day' : '$duration Days')
            : '');
    return VtuPackage(
      planId: (json['variation_code'] ??
                  json['planId'] ??
                  json['plan_id'] ??
                  json['code'] ??
                  json['id'])
              ?.toString() ??
          '',
      name: (json['name'] ?? json['plan_name'] ?? json['title'])?.toString() ??
          '',
      price: parsedPrice,
      validity: validity,
    );
  }
}

/// Result of VTU API validation (e.g. Meter Name or DSTV Account Name)
class VtuValidationResult {
  final bool isValid;
  final String customerName;
  final String accountNumber;
  final String? meterType;
  final String? errorMessage;

  VtuValidationResult({
    required this.isValid,
    required this.customerName,
    required this.accountNumber,
    this.meterType,
    this.errorMessage,
  });
}

/// Result of VTU Transaction API Execution
class VtuTransactionResult {
  final bool success;
  final String transactionId;
  final String reference;
  final String message;
  final String? token; // Electricity token if applicable

  VtuTransactionResult({
    required this.success,
    required this.transactionId,
    required this.reference,
    required this.message,
    this.token,
  });
}

/// Service for VTU (Virtual Top Up) and bill payment operations via the
/// authenticated Tranzfa backend API or debug-only VTU.ng Partner API v1 client.
class VtuService {
  static const String _vtuBaseUrlEnv = String.fromEnvironment(
    'VTU_BASE_URL',
    defaultValue: 'https://sandbox.vtu.ng/v1',
  );
  static const String _vtuSecretKeyEnv = String.fromEnvironment(
    'VTU_SECRET_KEY',
    defaultValue: '',
  );
  static const String _vtuPublicKeyEnv = String.fromEnvironment(
    'VTU_PUBLIC_KEY',
    defaultValue: '',
  );

  static const Duration _minVtuInterval = Duration(milliseconds: 1250);

  static String? _debugVtuBaseUrl;
  static String? _debugVtuSecretKey;
  static String? _debugVtuPublicKey;
  static http.Client? httpClient;

  static Future<void> _vtuQueue = Future.value();
  static DateTime? _lastVtuRequestAt;
  static String? _lastPackageError;

  static String? get lastPackageError => _lastPackageError;

  static http.Client get _client => httpClient ?? ApiService.httpClient;

  /// Configure VTU.ng API settings at runtime in debug builds (never release).
  static void configureVtuForDebug({
    String? secretKey,
    String? publicKey,
    String? baseUrl,
  }) {
    if (!kDebugMode) return;
    if (baseUrl != null &&
        baseUrl.trim().isNotEmpty &&
        !SecurityService.isAllowedEndpointUri(baseUrl)) {
      throw ArgumentError('Only secure HTTPS endpoints are permitted.');
    }
    _debugVtuSecretKey = secretKey;
    _debugVtuPublicKey = publicKey;
    _debugVtuBaseUrl = baseUrl;
  }

  /// Clear debug-only VTU.ng overrides and injected test HTTP client.
  static void resetVtuDebugConfig() {
    _debugVtuSecretKey = null;
    _debugVtuPublicKey = null;
    _debugVtuBaseUrl = null;
    httpClient = null;
    _lastVtuRequestAt = null;
    _vtuQueue = Future.value();
    _lastPackageError = null;
  }

  static String get _effectiveVtuSecretKey =>
      (_debugVtuSecretKey ?? _vtuSecretKeyEnv).trim();

  static String get _effectiveVtuPublicKey =>
      (_debugVtuPublicKey ?? _vtuPublicKeyEnv).trim();

  static String get effectivePublicKey => _effectiveVtuPublicKey;

  static String get _effectiveVtuBaseUrl {
    final secret = _effectiveVtuSecretKey;
    final raw = (_debugVtuBaseUrl ?? _vtuBaseUrlEnv).trim().replaceAll(RegExp(r'/+$'), '');
    if (raw.isEmpty) {
      return secret.startsWith('vtu_sk_live_')
          ? 'https://api.vtu.ng/v1'
          : 'https://sandbox.vtu.ng/v1';
    }
    if (secret.startsWith('vtu_sk_test_') && raw.contains('api.vtu.ng')) {
      return 'https://sandbox.vtu.ng/v1';
    }
    if (secret.startsWith('vtu_sk_live_') && raw.contains('sandbox.vtu.ng')) {
      return 'https://api.vtu.ng/v1';
    }
    return raw;
  }

  /// Direct client calls to VTU.ng are strictly restricted to debug builds
  /// when no Tranzfa backend URL is configured and a local debug secret key exists.
  static bool get isDirectVtuMode =>
      kDebugMode &&
      ApiService.baseUrl.trim().isEmpty &&
      _effectiveVtuSecretKey.isNotEmpty;

  static final List<VtuProvider> _airtimeProviders = [];
  static final List<VtuProvider> _dataProviders = [];
  static final List<VtuProvider> _electricityDiscos = [];
  static final List<VtuProvider> _cableProviders = [];
  static final Map<String, List<VtuPackage>> _dataPlansByProvider = {};
  static final Map<String, List<VtuPackage>> _dataPlansByProviderAndType = {};
  static final Map<String, List<VtuPackage>> _cablePackagesByProvider = {};
  static final Map<String, List<String>> _dataPlanTypesByProvider = {};
  static final Map<String, String> _activeDataPlanTypeByProvider = {};

  static List<VtuProvider> _providerListFor(VtuCategory category) {
    switch (category) {
      case VtuCategory.airtime:
        return _airtimeProviders;
      case VtuCategory.data:
        return _dataProviders;
      case VtuCategory.electricity:
        return _electricityDiscos;
      case VtuCategory.cableTv:
        return _cableProviders;
    }
  }

  /// Install or replace providers for [category] in the local session catalog.
  static void setProviders(VtuCategory category, List<VtuProvider> providers) {
    final target = _providerListFor(category);
    target
      ..clear()
      ..addAll(providers);
  }

  /// Install or replace packages for a given [category] and [providerCode].
  static void setPackages({
    required VtuCategory category,
    required String providerCode,
    required List<VtuPackage> packages,
    String? planType,
  }) {
    final key = providerCode.toLowerCase();
    if (category == VtuCategory.data) {
      final listCopy = List<VtuPackage>.from(packages);
      if (planType != null && planType.trim().isNotEmpty) {
        final normalizedType = planType.trim().toUpperCase();
        _dataPlansByProviderAndType['$key:$normalizedType'] = listCopy;
        if (listCopy.isNotEmpty) {
          _activeDataPlanTypeByProvider[key] = normalizedType;
          _dataPlansByProvider[key] = listCopy;
        } else {
          _dataPlansByProvider.putIfAbsent(key, () => const []);
        }
      } else {
        _dataPlansByProvider[key] = listCopy;
      }
    } else if (category == VtuCategory.cableTv) {
      _cablePackagesByProvider[key] = List<VtuPackage>.from(packages);
    }
  }

  /// Clear all cached providers and packages.
  static void clearCatalog() {
    _airtimeProviders.clear();
    _dataProviders.clear();
    _electricityDiscos.clear();
    _cableProviders.clear();
    _dataPlansByProvider.clear();
    _dataPlansByProviderAndType.clear();
    _cablePackagesByProvider.clear();
    _dataPlanTypesByProvider.clear();
    _activeDataPlanTypeByProvider.clear();
    _lastPackageError = null;
  }

  /// Fetch list of Airtime Providers
  static List<VtuProvider> getAirtimeProviders() =>
      List.unmodifiable(_airtimeProviders);

  /// Fetch list of Data Providers (falling back to airtime providers if unset)
  static List<VtuProvider> getDataProviders() => List.unmodifiable(
        _dataProviders.isNotEmpty ? _dataProviders : _airtimeProviders,
      );

  /// Fetch discovered Data plan types for a provider
  static List<String> getDataPlanTypes(String providerCode) => List.unmodifiable(
        _dataPlanTypesByProvider[providerCode.toLowerCase()] ?? const [],
      );

  /// Active loaded Data plan type for [providerCode]
  static String? activeDataPlanTypeFor(String providerCode) =>
      _activeDataPlanTypeByProvider[providerCode.toLowerCase()];

  /// Fetch Data Plans for a specific provider (and optional planType bucket)
  static List<VtuPackage> getDataPlans(
    String providerCode, {
    String? planType,
  }) {
    final key = providerCode.toLowerCase();
    if (planType != null && planType.trim().isNotEmpty) {
      final bucketKey = '$key:${planType.trim().toUpperCase()}';
      if (_dataPlansByProviderAndType.containsKey(bucketKey)) {
        return List.unmodifiable(_dataPlansByProviderAndType[bucketKey]!);
      }
      final hasAnyTypedBucket =
          _dataPlansByProviderAndType.keys.any((k) => k.startsWith('$key:'));
      if (hasAnyTypedBucket) {
        return const [];
      }
    }
    return List.unmodifiable(_dataPlansByProvider[key] ?? const []);
  }

  /// Fetch Electricity Discos
  static List<VtuProvider> getElectricityDiscos() =>
      List.unmodifiable(_electricityDiscos);

  /// Fetch Cable TV Providers
  static List<VtuProvider> getCableProviders() =>
      List.unmodifiable(_cableProviders);

  /// Fetch Cable TV Subscription Packages
  static List<VtuPackage> getCablePackages(String providerCode) =>
      List.unmodifiable(
        _cablePackagesByProvider[providerCode.toLowerCase()] ?? const [],
      );

  static String get _backendUrl => ApiService.baseUrl;
  static Map<String, String> get _headers => ApiService.authorizationHeaders;

  static Uri _vtuUri(String path) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$_effectiveVtuBaseUrl$normalizedPath');
  }

  static Map<String, String> _vtuHeaders({String? idempotencyUuid}) => {
        'Authorization': 'Bearer $_effectiveVtuSecretKey',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Cache-Control': 'no-cache',
        if (idempotencyUuid != null && idempotencyUuid.isNotEmpty)
          'Idempotency-Key': idempotencyUuid,
      };

  static Future<T> _enqueueVtuRequest<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _vtuQueue = _vtuQueue.catchError((_) {}).then((_) async {
      try {
        if (httpClient == null && _lastVtuRequestAt != null) {
          final elapsed = DateTime.now().difference(_lastVtuRequestAt!);
          if (elapsed < _minVtuInterval) {
            await Future.delayed(_minVtuInterval - elapsed);
          }
        }
        final result = await action();
        _lastVtuRequestAt = DateTime.now();
        completer.complete(result);
      } catch (error, stackTrace) {
        _lastVtuRequestAt = DateTime.now();
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  static Future<http.Response> _vtuGet(String path) async {
    final uri = _vtuUri(path);
    const retryMs = [1500, 2500];
    late http.Response response;
    for (var attempt = 0; attempt <= retryMs.length; attempt++) {
      response = await _enqueueVtuRequest(
        () => _client
            .get(uri, headers: _vtuHeaders())
            .timeout(const Duration(seconds: 12)),
      );
      if (response.statusCode != 429 || attempt == retryMs.length) {
        return response;
      }
      final delayMs = httpClient != null ? 10 : retryMs[attempt];
      await Future.delayed(Duration(milliseconds: delayMs));
    }
    return response;
  }

  static String _vtuCatalogType(VtuCategory category) {
    switch (category) {
      case VtuCategory.airtime:
        return 'airtime';
      case VtuCategory.data:
        return 'data';
      case VtuCategory.electricity:
        return 'electricity';
      case VtuCategory.cableTv:
        return 'cable_tv';
    }
  }

  static String _normalizeNetworkSlug(String raw) {
    final slug = raw.trim().toLowerCase();
    if (slug == '9mobile' || slug == 'etisalat' || slug == '9mobile-ng') {
      return 't2mobile';
    }
    return slug;
  }

  static List<VtuProvider> _defaultVtuProviders(VtuCategory category) {
    switch (category) {
      case VtuCategory.airtime:
        return [
          VtuProvider(id: 'mtn', name: 'MTN', code: 'mtn', iconAsset: '', category: category),
          VtuProvider(id: 'glo', name: 'Glo', code: 'glo', iconAsset: '', category: category),
          VtuProvider(id: 'airtel', name: 'Airtel', code: 'airtel', iconAsset: '', category: category),
          VtuProvider(id: 't2mobile', name: 'T2mobile', code: 't2mobile', iconAsset: '', category: category),
        ];
      case VtuCategory.data:
        return [
          VtuProvider(id: 'mtn', name: 'MTN', code: 'mtn', iconAsset: '', category: category),
          VtuProvider(id: 'glo', name: 'Glo', code: 'glo', iconAsset: '', category: category),
          VtuProvider(id: 'airtel', name: 'Airtel', code: 'airtel', iconAsset: '', category: category),
          VtuProvider(id: 't2mobile', name: 'T2mobile', code: 't2mobile', iconAsset: '', category: category),
          VtuProvider(id: 'smile', name: 'Smile', code: 'smile', iconAsset: '', category: category),
        ];
      case VtuCategory.electricity:
        return [
          VtuProvider(id: 'ikedc', name: 'IKEDC', code: 'ikedc', iconAsset: '', category: category),
          VtuProvider(id: 'ekedc', name: 'EKEDC', code: 'ekedc', iconAsset: '', category: category),
          VtuProvider(id: 'aedc', name: 'AEDC', code: 'aedc', iconAsset: '', category: category),
          VtuProvider(id: 'ibedc', name: 'IBEDC', code: 'ibedc', iconAsset: '', category: category),
          VtuProvider(id: 'bedc', name: 'BEDC', code: 'bedc', iconAsset: '', category: category),
          VtuProvider(id: 'eedc', name: 'EEDC', code: 'eedc', iconAsset: '', category: category),
          VtuProvider(id: 'phed', name: 'PHED', code: 'phed', iconAsset: '', category: category),
          VtuProvider(id: 'kedco', name: 'KEDCO', code: 'kedco', iconAsset: '', category: category),
          VtuProvider(id: 'kaedco', name: 'KAEDCO', code: 'kaedco', iconAsset: '', category: category),
          VtuProvider(id: 'jed', name: 'JED', code: 'jed', iconAsset: '', category: category),
          VtuProvider(id: 'abedc', name: 'ABEDC', code: 'abedc', iconAsset: '', category: category),
          VtuProvider(id: 'yedc', name: 'YEDC', code: 'yedc', iconAsset: '', category: category),
        ];
      case VtuCategory.cableTv:
        return [
          VtuProvider(id: 'dstv', name: 'DStv', code: 'dstv', iconAsset: '', category: category),
          VtuProvider(id: 'gotv', name: 'GOtv', code: 'gotv', iconAsset: '', category: category),
          VtuProvider(id: 'startimes', name: 'StarTimes', code: 'startimes', iconAsset: '', category: category),
        ];
    }
  }

  static List<VtuProvider> _parseCatalogProviders(
    dynamic decoded,
    String catalogType,
    VtuCategory category,
  ) {
    final result = <VtuProvider>[];
    final items = _extractList(decoded, ['data', 'providers', 'items']);
    for (final entry in items.whereType<Map<String, dynamic>>()) {
      final providersList = entry['providers'];
      if (providersList is List) {
        final entryType = entry['type']?.toString().trim().toLowerCase() ?? '';
        if (entryType.isEmpty || entryType == catalogType) {
          for (final rawProvider in providersList.whereType<Map<String, dynamic>>()) {
            final parsed = VtuProvider.fromJson(rawProvider, fallbackCategory: category);
            if (parsed.code.isNotEmpty && parsed.name.isNotEmpty) {
              result.add(parsed);
            }
          }
        }
      } else {
        final parsed = VtuProvider.fromJson(entry, fallbackCategory: category);
        if (parsed.code.isNotEmpty && parsed.name.isNotEmpty) {
          result.add(parsed);
        }
      }
    }
    return result;
  }

  static List<dynamic> _extractList(
    dynamic decoded,
    List<String> keys, {
    String? providerCode,
  }) {
    if (decoded is List) return decoded;
    if (decoded is Map<String, dynamic>) {
      for (final key in keys) {
        final value = decoded[key];
        if (value is List) return value;
      }
      final nested = decoded['data'];
      if (nested is Map<String, dynamic>) {
        if (providerCode != null && providerCode.trim().isNotEmpty) {
          final target = providerCode.trim().toLowerCase();
          for (final entry in nested.entries) {
            if (entry.key.trim().toLowerCase() == target && entry.value is List) {
              return entry.value as List;
            }
          }
        }
        for (final key in keys) {
          final value = nested[key];
          if (value is List) return value;
        }
      }
    }
    return const [];
  }

  static String? _extractVtuErrorMessage(dynamic decoded) {
    if (decoded is! Map<String, dynamic>) return null;
    final err = decoded['error'];
    if (err is Map<String, dynamic>) {
      final msg = err['message']?.toString().trim();
      if (msg != null && msg.isNotEmpty) return msg;
    }
    final top = decoded['message']?.toString().trim();
    if (top != null && top.isNotEmpty) return top;
    final errMsg = decoded['errorMessage']?.toString().trim();
    if (errMsg != null && errMsg.isNotEmpty) return errMsg;
    return null;
  }

  /// Load providers for [category] from VTU.ng (debug) or backend API.
  static Future<List<VtuProvider>> fetchProviders(
    VtuCategory category, {
    bool forceRefresh = false,
  }) async {
    final existing = _providerListFor(category);
    if (!forceRefresh && existing.isNotEmpty) {
      return List.unmodifiable(existing);
    }

    if (isDirectVtuMode) {
      try {
        final catalogType = _vtuCatalogType(category);
        final response = await _vtuGet(
          '/bills/catalog?type=${Uri.encodeQueryComponent(catalogType)}',
        );
        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body);
          final providers = _parseCatalogProviders(decoded, catalogType, category);
          if (providers.isNotEmpty) {
            setProviders(category, providers);
            return List.unmodifiable(providers);
          }
        } else if (response.statusCode == 403) {
          final fallback = _defaultVtuProviders(category);
          setProviders(category, fallback);
          return List.unmodifiable(fallback);
        }
      } catch (_) {
        if (kDebugMode) debugPrint('VtuService.fetchProviders(VTU.ng) failed.');
      }
      return List.unmodifiable(_providerListFor(category));
    }

    if (_backendUrl.trim().isEmpty ||
        !SecurityService.isAllowedEndpointUri(_backendUrl)) {
      return List.unmodifiable(_providerListFor(category));
    }
    try {
      final uri = Uri.parse(
        '$_backendUrl/api/v1/vtu/providers?category=${Uri.encodeQueryComponent(category.name)}',
      );
      final response = await _client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 12));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final rawList = _extractList(decoded, ['providers', 'items', 'data']);
        final providers = rawList
            .whereType<Map<String, dynamic>>()
            .map((item) => VtuProvider.fromJson(item, fallbackCategory: category))
            .where((item) => item.code.isNotEmpty && item.name.isNotEmpty)
            .toList();
        setProviders(category, providers);
        return List.unmodifiable(providers);
      }
    } catch (_) {
      if (kDebugMode) debugPrint('VtuService.fetchProviders failed.');
    }
    return List.unmodifiable(_providerListFor(category));
  }

  /// Load packages for [category] and [providerCode] from VTU.ng (debug) or backend API.
  static Future<List<VtuPackage>> fetchPackages({
    required VtuCategory category,
    required String providerCode,
    String? planType,
    bool forceRefresh = false,
  }) async {
    _lastPackageError = null;
    final key = providerCode.toLowerCase();
    final requestedType = planType?.trim().toUpperCase();
    final cached = category == VtuCategory.data
        ? getDataPlans(providerCode, planType: requestedType)
        : (category == VtuCategory.cableTv
            ? getCablePackages(providerCode)
            : const <VtuPackage>[]);

    if (providerCode.trim().isEmpty) return cached;
    if (!forceRefresh && cached.isNotEmpty) {
      if (category == VtuCategory.data && requestedType != null) {
        _activeDataPlanTypeByProvider[key] = requestedType;
        _dataPlansByProvider[key] = cached;
      }
      return cached;
    }

    if (isDirectVtuMode) {
      try {
        final slug = _normalizeNetworkSlug(providerCode);
        final path = category == VtuCategory.cableTv
            ? '/bills/cable-packages?provider=${Uri.encodeQueryComponent(slug)}'
            : '/bills/data-plans?network=${Uri.encodeQueryComponent(slug)}';
        final response = await _vtuGet(path);
        final decoded = jsonDecode(response.body);
        if (response.statusCode == 200) {
          final rawList = _extractList(
            decoded,
            ['data', 'packages', 'plans'],
            providerCode: slug,
          );
          final seenPlanIds = <String>{};
          final packages = <VtuPackage>[];
          for (final raw in rawList.whereType<Map<String, dynamic>>()) {
            final pkg = VtuPackage.fromJson(raw);
            if (pkg.planId.isEmpty || pkg.name.isEmpty) continue;
            if (!seenPlanIds.add(pkg.planId)) continue;
            packages.add(pkg);
          }
          setPackages(
            category: category,
            providerCode: providerCode,
            packages: packages,
          );
          return List.unmodifiable(packages);
        }
        _lastPackageError = _extractVtuErrorMessage(decoded) ??
            'Unable to load packages right now';
      } catch (_) {
        if (kDebugMode) debugPrint('VtuService.fetchPackages(VTU.ng) failed.');
      }
      return cached;
    }

    if (_backendUrl.trim().isEmpty ||
        !SecurityService.isAllowedEndpointUri(_backendUrl)) {
      return cached;
    }
    try {
      final uri = Uri.parse(
        '$_backendUrl/api/v1/vtu/packages?category=${Uri.encodeQueryComponent(category.name)}&providerCode=${Uri.encodeQueryComponent(providerCode)}',
      );
      final response = await _client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 12));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final err = _extractVtuErrorMessage(decoded);
        final rawList = _extractList(decoded, ['packages', 'plans', 'items', 'data']);
        final packages = rawList
            .whereType<Map<String, dynamic>>()
            .map(VtuPackage.fromJson)
            .where((item) => item.planId.isNotEmpty && item.name.isNotEmpty)
            .toList();
        if (packages.isEmpty && err != null) {
          _lastPackageError = err;
        }
        setPackages(
          category: category,
          providerCode: providerCode,
          packages: packages,
        );
        return List.unmodifiable(packages);
      }
    } catch (_) {
      if (kDebugMode) debugPrint('VtuService.fetchPackages failed.');
    }
    return cached;
  }

  /// Validate Meter Number / SmartCard Number via VTU.ng (debug) or backend.
  static Future<VtuValidationResult> validateCustomerAccount({
    required String serviceCode,
    required String accountNumber,
    required String type,
  }) async {
    if (isDirectVtuMode) {
      final normalizedType = type.trim().toLowerCase();
      final isElectricity =
          normalizedType == 'prepaid' || normalizedType == 'postpaid';
      try {
        final response = await _enqueueVtuRequest(
          () => _client
              .post(
                _vtuUri(isElectricity
                    ? '/bills/electricity/verify-meter'
                    : '/bills/cable-tv/verify-smartcard'),
                headers: _vtuHeaders(),
                body: jsonEncode(
                  isElectricity
                      ? {
                          'disco_slug': serviceCode.trim().toLowerCase(),
                          'meter_number': accountNumber.trim(),
                          'meter_type': normalizedType,
                        }
                      : {
                          'provider': serviceCode.trim().toLowerCase(),
                          'smartcard_number': accountNumber.trim(),
                        },
                ),
              )
              .timeout(const Duration(seconds: 15)),
        );

        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final verification =
              decoded['verification'] is Map<String, dynamic>
                  ? decoded['verification'] as Map<String, dynamic>
                  : (decoded['data'] is Map<String, dynamic>
                      ? decoded['data'] as Map<String, dynamic>
                      : decoded);
          final customerName = (verification['customer_name'] ??
                  verification['customerName'] ??
                  verification['name'])
              ?.toString()
              .trim() ??
              '';
          if (response.statusCode == 200 && customerName.isNotEmpty) {
            return VtuValidationResult(
              isValid: true,
              customerName: customerName,
              accountNumber: accountNumber,
              meterType: verification['meter_type']?.toString() ?? type,
            );
          }
          return VtuValidationResult(
            isValid: false,
            customerName: '',
            accountNumber: accountNumber,
            meterType: type,
            errorMessage: _extractVtuErrorMessage(decoded) ??
                'Unable to verify customer details.',
          );
        }
      } catch (_) {
        if (kDebugMode) {
          debugPrint('VtuService.validateCustomerAccount(VTU.ng) failed.');
        }
      }
      return VtuValidationResult(
        isValid: false,
        customerName: '',
        accountNumber: accountNumber,
        meterType: type,
        errorMessage: 'Customer verification failed. Please check the details and retry.',
      );
    }

    if (_backendUrl.trim().isEmpty ||
        !SecurityService.isAllowedEndpointUri(_backendUrl)) {
      return VtuValidationResult(
        isValid: false,
        customerName: '',
        accountNumber: accountNumber,
        meterType: type,
        errorMessage: 'Customer verification is unavailable. Please try again later.',
      );
    }
    try {
      final response = await _client.post(
        Uri.parse('$_backendUrl/api/v1/vtu/verify'),
        headers: _headers,
        body: jsonEncode({
          'serviceCode': serviceCode,
          'accountNumber': accountNumber,
          'type': type,
        }),
      ).timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return VtuValidationResult(
          isValid: data['isValid'] == true,
          customerName: data['customerName'] ?? '',
          accountNumber: accountNumber,
          meterType: data['meterType'] ?? type,
          errorMessage: data['errorMessage'],
        );
      }
    } catch (_) {
      if (kDebugMode) debugPrint('VtuService.validateCustomerAccount failed.');
    }

    return VtuValidationResult(
      isValid: false,
      customerName: '',
      accountNumber: accountNumber,
      meterType: type,
      errorMessage: 'Customer verification is unavailable. Please try again later.',
    );
  }

  /// Purchase Airtime via live Bills API
  static Future<VtuTransactionResult> purchaseAirtime({
    required String phone,
    required String networkCode,
    required double amount,
    bool? ported,
  }) async {
    return _executePurchase(
      category: 'airtime',
      serviceCode: networkCode,
      phone: phone,
      amount: amount,
      ported: ported,
    );
  }

  /// Purchase Data Bundle via live Bills API
  static Future<VtuTransactionResult> purchaseDataBundle({
    required String phone,
    required String networkCode,
    required String planId,
    required String planName,
    required double amount,
    bool? ported,
  }) async {
    return _executePurchase(
      category: 'data',
      serviceCode: networkCode,
      phone: phone,
      amount: amount,
      planId: planId,
      planName: planName,
      ported: ported,
    );
  }

  /// Pay Electricity Bill via live Bills API
  static Future<VtuTransactionResult> payElectricityBill({
    required String discoCode,
    required String meterNumber,
    required String meterType,
    required double amount,
    required String customerPhone,
  }) async {
    return _executePurchase(
      category: 'electricity',
      serviceCode: discoCode,
      accountNumber: meterNumber,
      meterType: meterType,
      phone: customerPhone,
      amount: amount,
    );
  }

  /// Pay Cable TV Subscription via live Bills API
  static Future<VtuTransactionResult> payCableTvSubscription({
    required String tvProviderCode,
    required String smartcardNo,
    required String planId,
    required String planName,
    required double amount,
    String customerPhone = '',
  }) async {
    return _executePurchase(
      category: 'cableTv',
      serviceCode: tvProviderCode,
      accountNumber: smartcardNo,
      phone: customerPhone,
      amount: amount,
      planId: planId,
      planName: planName,
    );
  }

  /// Core purchase method. Uses VTU.ng directly in debug local mode when
  /// configured, otherwise routes through the authenticated Tranzfa backend.
  static Future<VtuTransactionResult> _executePurchase({
    required String category,
    required String serviceCode,
    required double amount,
    String? phone,
    String? accountNumber,
    String? meterType,
    String? planId,
    String? planName,
    bool? ported,
  }) async {
    final idempotencyUuid = SecurityService.generateUuidV4();
    if (amount <= 0 || !amount.isFinite || serviceCode.trim().isEmpty) {
      return VtuTransactionResult(
        success: false,
        transactionId: idempotencyUuid,
        reference: idempotencyUuid,
        message: 'Enter a valid provider and amount.',
      );
    }

    if (isDirectVtuMode) {
      final normalizedSlug = _normalizeNetworkSlug(serviceCode);
      final detected = phone != null ? detectNigerianNetworkSlug(phone) : null;
      final isPorted = ported ??
          (detected != null &&
              _normalizeNetworkSlug(detected) != normalizedSlug);
      late final String path;
      late final Map<String, dynamic> payload;
      switch (category) {
        case 'airtime':
          path = '/bills/airtime';
          payload = {
            'phone': (phone ?? '').trim(),
            'network': normalizedSlug,
            'amount': amount,
            'ported': isPorted,
          };
          break;
        case 'data':
          path = '/bills/data';
          payload = {
            'phone': (phone ?? '').trim(),
            'network': normalizedSlug,
            'variation_code': (planId ?? '').trim(),
            'ported': isPorted,
          };
          break;
        case 'electricity':
          path = '/bills/electricity';
          payload = {
            'disco_slug': serviceCode.trim().toLowerCase(),
            'meter_number': (accountNumber ?? '').trim(),
            'meter_type':
                (meterType ?? 'prepaid').toLowerCase() == 'postpaid'
                    ? 'postpaid'
                    : 'prepaid',
            'amount': amount,
          };
          break;
        case 'cableTv':
        default:
          path = '/bills/cable-tv';
          final trimmedPlan = (planId ?? '').trim();
          payload = {
            'provider': serviceCode.trim().toLowerCase(),
            'smartcard_number': (accountNumber ?? '').trim(),
            if (trimmedPlan.isNotEmpty) ...{
              'subscription_type': 'change',
              'variation_code': trimmedPlan,
              'amount': amount,
              'quantity': 1,
            } else ...{
              'subscription_type': 'renew',
              'quantity': 1,
            },
          };
          break;
      }

      try {
        final response = await _enqueueVtuRequest(
          () => _client
              .post(
                _vtuUri(path),
                headers: _vtuHeaders(idempotencyUuid: idempotencyUuid),
                body: jsonEncode(payload),
              )
              .timeout(const Duration(seconds: 25)),
        );

        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final txObj = decoded['transaction'] is Map<String, dynamic>
              ? decoded['transaction'] as Map<String, dynamic>
              : (decoded['data'] is Map<String, dynamic>
                  ? decoded['data'] as Map<String, dynamic>
                  : decoded);
          final statusObj = txObj['status'];
          final statusValue = (statusObj is Map<String, dynamic>
                  ? statusObj['value']
                  : (statusObj ?? decoded['status']))
              ?.toString()
              .trim()
              .toLowerCase();

          final httpOk = response.statusCode >= 200 && response.statusCode < 300;
          final isFailed = statusValue == 'failed' ||
              statusValue == 'refunded' ||
              statusValue == 'cancelled' ||
              statusValue == 'error';
          final statusOk = httpOk && !isFailed;

          final ref = (txObj['reference'] ??
                  txObj['id'] ??
                  txObj['reference_code'] ??
                  idempotencyUuid)
              .toString();
          final metadata = txObj['metadata'] is Map<String, dynamic>
              ? txObj['metadata'] as Map<String, dynamic>
              : txObj;
          final token = (metadata['electricity_token'] ??
                  metadata['token'] ??
                  metadata['pin'])
              ?.toString();
          final msg = (_extractVtuErrorMessage(decoded) ??
                  txObj['failure_reason']?.toString() ??
                  (statusOk
                      ? 'Transaction successful.'
                      : 'Transaction failed. Please retry.'))
              .toString();
          return VtuTransactionResult(
            success: statusOk,
            transactionId: ref,
            reference: ref,
            message: msg,
            token: token,
          );
        }
      } catch (_) {
        if (kDebugMode) debugPrint('VtuService._executePurchase(VTU.ng) failed.');
        return VtuTransactionResult(
          success: false,
          transactionId: idempotencyUuid,
          reference: idempotencyUuid,
          message: 'Network error. Please check your connection and retry.',
        );
      }

      return VtuTransactionResult(
        success: false,
        transactionId: idempotencyUuid,
        reference: idempotencyUuid,
        message: 'Transaction failed. Please retry.',
      );
    }

    if (_backendUrl.trim().isEmpty ||
        !SecurityService.isAllowedEndpointUri(_backendUrl)) {
      return VtuTransactionResult(
        success: false,
        transactionId: idempotencyUuid,
        reference: idempotencyUuid,
        message: 'Bill payment service is not configured cleanly. Please try again later.',
      );
    }
    try {
      final response = await _client.post(
        Uri.parse('$_backendUrl/api/v1/vtu/purchase'),
        headers: _headers,
        body: jsonEncode({
          'category': category,
          'serviceCode': serviceCode,
          'phone': phone,
          'accountNumber': accountNumber,
          'meterType': meterType,
          'amount': amount,
          'planId': planId,
          'planName': planName,
          'idempotencyKey': idempotencyUuid,
          if (ported != null) 'ported': ported,
        }),
      ).timeout(const Duration(seconds: 20));

      final data = jsonDecode(response.body);

      if ((response.statusCode == 200 || response.statusCode == 202) && data['success'] == true) {
        return VtuTransactionResult(
          success: true,
          transactionId: data['transaction']?['id']?.toString() ?? data['transactionId']?.toString() ?? idempotencyUuid,
          reference: data['reference']?.toString() ?? idempotencyUuid,
          message: data['message'] ?? 'Transaction successful.',
          token: data['token'],
        );
      }

      return VtuTransactionResult(
        success: false,
        transactionId: idempotencyUuid,
        reference: idempotencyUuid,
        message: data['message'] ?? 'Transaction failed. Please retry.',
      );
    } catch (_) {
      if (kDebugMode) debugPrint('VtuService._executePurchase failed.');
      return VtuTransactionResult(
        success: false,
        transactionId: idempotencyUuid,
        reference: idempotencyUuid,
        message: 'Network error. Please check your connection and retry.',
      );
    }
  }

  static const Set<String> _mtnPrefixes5 = {'07025', '07026'};
  static const Set<String> _smilePrefixes5 = {'07020'};
  static const Set<String> _mtnPrefixes4 = {
    '0703',
    '0704',
    '0706',
    '0707',
    '0803',
    '0806',
    '0810',
    '0813',
    '0814',
    '0816',
    '0903',
    '0906',
    '0913',
    '0916',
  };
  static const Set<String> _airtelPrefixes4 = {
    '0701',
    '0708',
    '0802',
    '0808',
    '0812',
    '0901',
    '0902',
    '0904',
    '0907',
    '0911',
    '0912',
  };
  static const Set<String> _gloPrefixes4 = {
    '0705',
    '0805',
    '0807',
    '0811',
    '0815',
    '0905',
    '0915',
  };
  static const Set<String> _nineMobilePrefixes4 = {
    '0809',
    '0817',
    '0818',
    '0908',
    '0909',
  };

  static String _normalizeNigerianLocalDigits(String rawPhone) {
    var digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('00234') && digits.length >= 8) {
      digits = '0${digits.substring(5)}';
    } else if (digits.startsWith('234') && digits.length >= 6) {
      digits = '0${digits.substring(3)}';
    } else if (digits.length >= 3 &&
        !digits.startsWith('0') &&
        (digits.startsWith('7') ||
            digits.startsWith('8') ||
            digits.startsWith('9'))) {
      digits = '0$digits';
    }
    return digits;
  }

  /// Extracts the normalized local prefix (`0702x` for 5 digits, otherwise 4 digits).
  static String? extractNigerianNetworkPrefix(String rawPhone) {
    final digits = _normalizeNigerianLocalDigits(rawPhone);
    if (digits.startsWith('0702')) {
      return digits.length >= 5 ? digits.substring(0, 5) : null;
    }
    if (digits.length < 4) return null;
    return digits.substring(0, 4);
  }

  /// Identifies the canonical network slug (`mtn`, `airtel`, `glo`, `9mobile`, `smile`)
  /// from a Nigerian phone number prefix.
  static String? detectNigerianNetworkSlug(String rawPhone) {
    final prefix = extractNigerianNetworkPrefix(rawPhone);
    if (prefix == null) return null;
    if (_mtnPrefixes5.contains(prefix)) return 'mtn';
    if (_smilePrefixes5.contains(prefix)) return 'smile';
    if (prefix.length < 4) return null;
    final p4 = prefix.substring(0, 4);
    if (_mtnPrefixes4.contains(p4)) return 'mtn';
    if (_airtelPrefixes4.contains(p4)) return 'airtel';
    if (_gloPrefixes4.contains(p4)) return 'glo';
    if (_nineMobilePrefixes4.contains(p4)) return '9mobile';
    return null;
  }

  /// Returns a clean UI display name for a detected carrier slug.
  static String? detectedNetworkDisplayName(String? slug) {
    switch (slug?.trim().toLowerCase()) {
      case 'mtn':
        return 'MTN';
      case 'airtel':
        return 'Airtel';
      case 'glo':
        return 'Glo';
      case '9mobile':
      case 't2mobile':
        return '9mobile';
      case 'smile':
        return 'Smile';
      default:
        return null;
    }
  }

  /// Matches the provider in [providers] corresponding to the detected phone prefix.
  static VtuProvider? matchProviderForPhone(
    String rawPhone,
    List<VtuProvider> providers,
  ) {
    final slug = detectNigerianNetworkSlug(rawPhone);
    if (slug == null) return null;
    for (final provider in providers) {
      final code = provider.code.trim().toLowerCase();
      if (code == slug ||
          (slug == '9mobile' && code == 't2mobile') ||
          VtuProvider.deriveSlug('${provider.code} ${provider.name}') == slug) {
        return provider;
      }
    }
    return null;
  }
}
