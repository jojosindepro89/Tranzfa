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
    if (lower.contains('9mobile') || lower.contains('etisalat')) return '9mobile';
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
    final name = json['name']?.toString() ?? '';
    final explicitCode = (json['slug'] ?? json['provider_id'] ?? json['code'])
            ?.toString()
            .trim() ??
        '';
    final code = explicitCode.isNotEmpty ? explicitCode : deriveSlug(name);
    return VtuProvider(
      id: (json['id'] ?? json['code'] ?? code).toString(),
      name: name,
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
    final rawPrice = json['price'] ?? json['amount'];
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
      planId: (json['planId'] ??
                  json['plan_id'] ??
                  json['variation_code'] ??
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
/// authenticated backend API or debug-only Pairgate API v1 integration.
class VtuService {
  static const String _pairgateBaseUrlEnv = String.fromEnvironment(
    'PAIRGATE_BASE_URL',
    defaultValue: 'https://pairgate.com/api/v1',
  );
  static const String _pairgateApiKeyEnv = String.fromEnvironment(
    'PAIRGATE_API_KEY',
    defaultValue: '',
  );
  static const bool _pairgateTestModeEnv = bool.fromEnvironment(
    'PAIRGATE_USE_TEST_MODE',
    defaultValue: false,
  );

  static const List<String> _planTypePriority = [
    'GIFTING',
    'CG',
    'AWOOF',
    'SME',
  ];
  static const Duration _minPairgateInterval = Duration(milliseconds: 1250);

  static String? _debugPairgateBaseUrl;
  static String? _debugPairgateApiKey;
  static bool? _debugPairgateUseTestMode;
  static http.Client? httpClient;

  static Future<void> _pairgateQueue = Future.value();
  static DateTime? _lastPairgateRequestAt;

  static http.Client get _client => httpClient ?? http.Client();

  /// Configure Pairgate API settings at runtime in debug builds (never release).
  static void configurePairgateForDebug({
    String? apiKey,
    String? baseUrl,
    bool? useTestMode,
  }) {
    if (!kDebugMode) return;
    if (baseUrl != null &&
        baseUrl.trim().isNotEmpty &&
        !SecurityService.isAllowedEndpointUri(baseUrl)) {
      throw ArgumentError('Only secure HTTPS endpoints are permitted.');
    }
    _debugPairgateApiKey = apiKey;
    _debugPairgateBaseUrl = baseUrl;
    _debugPairgateUseTestMode = useTestMode;
  }

  /// Clear debug-only Pairgate overrides and injected test HTTP client.
  static void resetPairgateDebugConfig() {
    _debugPairgateApiKey = null;
    _debugPairgateBaseUrl = null;
    _debugPairgateUseTestMode = null;
    httpClient = null;
    _lastPairgateRequestAt = null;
    _pairgateQueue = Future.value();
  }

  static String get _effectivePairgateApiKey =>
      (_debugPairgateApiKey ?? _pairgateApiKeyEnv).trim();

  static String get _effectivePairgateBaseUrl {
    final raw = (_debugPairgateBaseUrl ?? _pairgateBaseUrlEnv).trim();
    if (raw.isEmpty) return 'https://pairgate.com/api/v1';
    return raw.replaceAll(RegExp(r'/+$'), '');
  }

  static bool get _effectivePairgateUseTestMode =>
      _debugPairgateUseTestMode ?? _pairgateTestModeEnv;

  /// Direct client calls to Pairgate are strictly restricted to debug builds
  /// when no Tranzfa backend URL is configured and a local debug key exists.
  static bool get isDirectPairgateMode =>
      kDebugMode &&
      ApiService.baseUrl.trim().isEmpty &&
      _effectivePairgateApiKey.isNotEmpty;

  static final List<VtuProvider> _airtimeProviders = [];
  static final List<VtuProvider> _dataProviders = [];
  static final List<VtuProvider> _electricityDiscos = [];
  static final List<VtuProvider> _cableProviders = [];
  static final Map<String, List<VtuPackage>> _dataPlansByProvider = {};
  static final Map<String, List<VtuPackage>> _dataPlansByProviderAndType = {};
  static final Map<String, List<VtuPackage>> _cablePackagesByProvider = {};
  static Map<String, List<String>> _dataPlanTypesByProvider = {};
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
  }

  /// Fetch list of Airtime Providers
  static List<VtuProvider> getAirtimeProviders() =>
      List.unmodifiable(_airtimeProviders);

  /// Fetch list of Data Providers (falling back to airtime providers if unset)
  static List<VtuProvider> getDataProviders() => List.unmodifiable(
        _dataProviders.isNotEmpty ? _dataProviders : _airtimeProviders,
      );

  /// Fetch discovered Data plan types (e.g. GIFTING, CG, AWOOF, SME) for a provider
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

  static Uri _pairgateUri(String path) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final prefix = _effectivePairgateUseTestMode ? '/test' : '';
    return Uri.parse('$_effectivePairgateBaseUrl$prefix$normalizedPath');
  }

  static Map<String, String> get _pairgateHeaders => {
        'Authorization': 'Bearer $_effectivePairgateApiKey',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Cache-Control': 'no-cache',
      };

  static Future<T> _enqueuePairgateRequest<T>(
    Future<T> Function() action,
  ) {
    final completer = Completer<T>();
    _pairgateQueue = _pairgateQueue.catchError((_) {}).then((_) async {
      try {
        if (httpClient == null && _lastPairgateRequestAt != null) {
          final elapsed = DateTime.now().difference(_lastPairgateRequestAt!);
          if (elapsed < _minPairgateInterval) {
            await Future.delayed(_minPairgateInterval - elapsed);
          }
        }
        final result = await action();
        _lastPairgateRequestAt = DateTime.now();
        completer.complete(result);
      } catch (error, stackTrace) {
        _lastPairgateRequestAt = DateTime.now();
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  static Future<http.Response> _pairgateGet(String path) async {
    final uri = _pairgateUri(path);
    const retryMs = [1500, 2500, 3500];
    late http.Response response;
    for (var attempt = 0; attempt <= retryMs.length; attempt++) {
      response = await _enqueuePairgateRequest(
        () => _client
            .get(uri, headers: _pairgateHeaders)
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
        final combined = <dynamic>[];
        for (final value in nested.values) {
          if (value is List) combined.addAll(value);
        }
        if (combined.isNotEmpty) return combined;
      }
    }
    return const [];
  }

  static String _pairgateProviderSegment(VtuCategory category) {
    switch (category) {
      case VtuCategory.airtime:
        return 'airtime';
      case VtuCategory.data:
        return 'data';
      case VtuCategory.electricity:
        return 'electricity';
      case VtuCategory.cableTv:
        return 'tv';
    }
  }

  static List<String> _sortPlanTypesByPriority(List<String> rawTypes) {
    final normalized = <String>[];
    for (final raw in rawTypes) {
      final upper = raw.trim().toUpperCase();
      if (upper.isNotEmpty && !normalized.contains(upper)) {
        normalized.add(upper);
      }
    }
    normalized.sort((a, b) {
      final idxA = _planTypePriority.indexOf(a);
      final idxB = _planTypePriority.indexOf(b);
      if (idxA != -1 && idxB != -1) return idxA.compareTo(idxB);
      if (idxA != -1) return -1;
      if (idxB != -1) return 1;
      return a.compareTo(b);
    });
    return normalized;
  }

  static Future<bool> _loadPairgateDataCategoriesAndProviders() async {
    try {
      final response = await _pairgateGet('/data-plans/categories');
      if (response.statusCode != 200) return false;
      final decoded = jsonDecode(response.body);
      final parsedTypes = <String, List<String>>{};
      final parsedProviders = <VtuProvider>[];
      final seenProviderCodes = <String>{};
      final data = decoded is Map<String, dynamic> ? decoded['data'] : decoded;

      if (data is List) {
        for (final item in data.whereType<Map<String, dynamic>>()) {
          final rawName =
              (item['provider_name'] ?? item['provider'] ?? item['name'])
                      ?.toString()
                      .trim() ??
                  '';
          final rawSlug =
              (item['provider_slug'] ?? item['slug'])?.toString().trim() ?? '';
          final key = (rawSlug.isNotEmpty
                  ? rawSlug
                  : VtuProvider.deriveSlug(rawName))
              .toLowerCase();
          final planType = item['plan_type']?.toString().trim() ?? '';
          if (key.isNotEmpty) {
            if (rawName.isNotEmpty && seenProviderCodes.add(key)) {
              parsedProviders.add(
                VtuProvider(
                  id: item['provider_id']?.toString() ?? key,
                  name: rawName,
                  code: key,
                  iconAsset: VtuProvider._extractLogoUrl(item),
                  category: VtuCategory.data,
                ),
              );
            }
            if (planType.isNotEmpty) {
              parsedTypes.putIfAbsent(key, () => []).add(planType);
            }
          }
        }
      } else if (data is Map<String, dynamic>) {
        for (final entry in data.entries) {
          final key = VtuProvider.deriveSlug(entry.key).toLowerCase();
          if (key.isEmpty) continue;
          if (seenProviderCodes.add(key)) {
            parsedProviders.add(
              VtuProvider(
                id: key,
                name: entry.key,
                code: key,
                iconAsset: '',
                category: VtuCategory.data,
              ),
            );
          }
          if (entry.value is List) {
            parsedTypes[key] = (entry.value as List)
                .map((v) => v.toString().trim())
                .where((v) => v.isNotEmpty)
                .toList();
          }
        }
      }

      if (parsedTypes.isNotEmpty) {
        _dataPlanTypesByProvider = {
          for (final entry in parsedTypes.entries)
            entry.key: _sortPlanTypesByPriority(entry.value),
        };
      }
      if (parsedProviders.isNotEmpty) {
        setProviders(VtuCategory.data, parsedProviders);
        return true;
      }
    } catch (_) {
      if (kDebugMode) {
        debugPrint('VtuService._loadPairgateDataCategoriesAndProviders failed.');
      }
    }
    return false;
  }

  /// Load providers for [category] from Pairgate (debug) or backend API.
  static Future<List<VtuProvider>> fetchProviders(
    VtuCategory category, {
    bool forceRefresh = false,
  }) async {
    final existing = _providerListFor(category);
    if (!forceRefresh && existing.isNotEmpty) {
      return List.unmodifiable(existing);
    }

    if (isDirectPairgateMode) {
      if (category == VtuCategory.data) {
        final loadedFromCategories =
            await _loadPairgateDataCategoriesAndProviders();
        if (loadedFromCategories) {
          return List.unmodifiable(_dataProviders);
        }
      }
      try {
        final segment = _pairgateProviderSegment(category);
        final response = await _pairgateGet('/providers/$segment');
        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body);
          final rawList = _extractList(decoded, ['data', 'providers', 'items']);
          final providers = rawList
              .whereType<Map<String, dynamic>>()
              .map(
                (item) => VtuProvider.fromJson(item, fallbackCategory: category),
              )
              .where((item) => item.code.isNotEmpty && item.name.isNotEmpty)
              .toList();
          setProviders(category, providers);
          return List.unmodifiable(providers);
        }
      } catch (_) {
        if (kDebugMode) debugPrint('VtuService.fetchProviders(Pairgate) failed.');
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

  static Future<List<VtuPackage>> _fetchSinglePairgateDataPlanType({
    required String providerCode,
    required String planType,
  }) async {
    final response = await _pairgateGet(
      '/data-plans?provider_id=${Uri.encodeQueryComponent(providerCode)}&plan_type=${Uri.encodeQueryComponent(planType)}',
    );
    if (response.statusCode != 200) return const [];
    final decoded = jsonDecode(response.body);
    final rawList = _extractList(
      decoded,
      ['packages', 'plans', 'data'],
      providerCode: providerCode,
    );
    final seenPlanIds = <String>{};
    final packages = <VtuPackage>[];
    for (final raw in rawList.whereType<Map<String, dynamic>>()) {
      final pkg = VtuPackage.fromJson(raw);
      if (pkg.planId.isEmpty || pkg.name.isEmpty) continue;
      if (!seenPlanIds.add(pkg.planId)) continue;
      final normalizedName =
          pkg.name.toLowerCase().contains(planType.toLowerCase())
              ? pkg.name
              : '${pkg.name} ($planType)';
      packages.add(
        VtuPackage(
          planId: pkg.planId,
          name: normalizedName,
          price: pkg.price,
          validity: pkg.validity,
        ),
      );
    }
    return packages;
  }

  /// Load packages for [category] and [providerCode] from Pairgate or backend API.
  static Future<List<VtuPackage>> fetchPackages({
    required VtuCategory category,
    required String providerCode,
    String? planType,
    bool forceRefresh = false,
  }) async {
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

    if (isDirectPairgateMode) {
      try {
        if (category == VtuCategory.cableTv) {
          final response = await _pairgateGet(
            '/cable-plans?provider_id=${Uri.encodeQueryComponent(providerCode)}',
          );
          if (response.statusCode == 200) {
            final decoded = jsonDecode(response.body);
            final rawList = _extractList(
              decoded,
              ['packages', 'plans', 'data'],
              providerCode: providerCode,
            );
            final packages = rawList
                .whereType<Map<String, dynamic>>()
                .map(VtuPackage.fromJson)
                .where((item) => item.planId.isNotEmpty && item.name.isNotEmpty)
                .toList();
            setPackages(
              category: category,
              providerCode: providerCode,
              packages: packages,
            );
            return List.unmodifiable(packages);
          }
        } else if (category == VtuCategory.data) {
          if (getDataPlanTypes(providerCode).isEmpty) {
            await _loadPairgateDataCategoriesAndProviders();
          }
          final discoveredTypes = getDataPlanTypes(providerCode);
          final availableTypes = discoveredTypes.isNotEmpty
              ? discoveredTypes
              : _planTypePriority;

          if (requestedType != null && requestedType.isNotEmpty) {
            final packages = await _fetchSinglePairgateDataPlanType(
              providerCode: providerCode,
              planType: requestedType,
            );
            setPackages(
              category: category,
              providerCode: providerCode,
              packages: packages,
              planType: requestedType,
            );
            if (packages.isNotEmpty) {
              _activeDataPlanTypeByProvider[key] = requestedType;
              _dataPlansByProvider[key] = List<VtuPackage>.from(packages);
            }
            return List.unmodifiable(packages);
          }

          for (final candidateType in availableTypes) {
            final packages = await _fetchSinglePairgateDataPlanType(
              providerCode: providerCode,
              planType: candidateType,
            );
            setPackages(
              category: category,
              providerCode: providerCode,
              packages: packages,
              planType: candidateType,
            );
            if (packages.isNotEmpty) {
              return List.unmodifiable(packages);
            }
          }
          return const [];
        }
      } catch (_) {
        if (kDebugMode) debugPrint('VtuService.fetchPackages(Pairgate) failed.');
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
        final rawList = _extractList(decoded, ['packages', 'plans', 'items', 'data']);
        final packages = rawList
            .whereType<Map<String, dynamic>>()
            .map(VtuPackage.fromJson)
            .where((item) => item.planId.isNotEmpty && item.name.isNotEmpty)
            .toList();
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

  /// Validate Meter Number / SmartCard Number via Pairgate (debug) or backend.
  static Future<VtuValidationResult> validateCustomerAccount({
    required String serviceCode,
    required String accountNumber,
    required String type,
  }) async {
    if (isDirectPairgateMode) {
      final normalizedType = type.trim().toLowerCase();
      final isElectricity =
          normalizedType == 'prepaid' || normalizedType == 'postpaid';
      try {
        final response = await _enqueuePairgateRequest(
          () => _client
              .post(
                _pairgateUri(isElectricity ? '/electricity/verify' : '/cable/verify'),
                headers: _pairgateHeaders,
                body: jsonEncode(
                  isElectricity
                      ? {
                          'provider_id': serviceCode,
                          'meter_number': accountNumber,
                          'meter_type': normalizedType == 'postpaid' ? 2 : 1,
                        }
                      : {
                          'provider_id': serviceCode,
                          'smartcard': accountNumber,
                        },
                ),
              )
              .timeout(const Duration(seconds: 15)),
        );

        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final statusOk = response.statusCode == 200 &&
              (decoded['code'] == 200 ||
                  decoded['status']?.toString().toLowerCase() == 'success');
          final dataObj = decoded['data'] is Map<String, dynamic>
              ? decoded['data'] as Map<String, dynamic>
              : decoded;
          final customerName = (dataObj['customer_name'] ??
                      dataObj['customerName'] ??
                      dataObj['name'])
                  ?.toString()
                  .trim() ??
              '';
          if (statusOk && customerName.isNotEmpty) {
            return VtuValidationResult(
              isValid: true,
              customerName: customerName,
              accountNumber: accountNumber,
              meterType: type,
            );
          }
          return VtuValidationResult(
            isValid: false,
            customerName: '',
            accountNumber: accountNumber,
            meterType: type,
            errorMessage: decoded['message']?.toString() ??
                'Unable to verify customer details.',
          );
        }
      } catch (_) {
        if (kDebugMode) debugPrint('VtuService.validateCustomerAccount(Pairgate) failed.');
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
  }) async {
    return _executePurchase(
      category: 'airtime',
      serviceCode: networkCode,
      phone: phone,
      amount: amount,
    );
  }

  /// Purchase Data Bundle via live Bills API
  static Future<VtuTransactionResult> purchaseDataBundle({
    required String phone,
    required String networkCode,
    required String planId,
    required String planName,
    required double amount,
  }) async {
    return _executePurchase(
      category: 'data',
      serviceCode: networkCode,
      phone: phone,
      amount: amount,
      planId: planId,
      planName: planName,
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

  /// Core purchase method. Uses Pairgate directly in debug local mode when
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
  }) async {
    final requestId = SecurityService.generateIdempotencyKey('PG${category.toUpperCase()}');
    if (amount <= 0 || !amount.isFinite || serviceCode.trim().isEmpty) {
      return VtuTransactionResult(
        success: false,
        transactionId: requestId,
        reference: requestId,
        message: 'Enter a valid provider and amount.',
      );
    }

    if (isDirectPairgateMode) {
      late final String path;
      late final Map<String, dynamic> payload;
      switch (category) {
        case 'airtime':
          path = '/airtime/purchase';
          payload = {
            'provider_id': serviceCode,
            'amount': amount,
            'recipient': phone ?? '',
            'reference': requestId,
          };
          break;
        case 'data':
          path = '/data/purchase';
          payload = {
            'provider_id': serviceCode,
            'plan_id': planId ?? '',
            'recipient': phone ?? '',
            'reference': requestId,
          };
          break;
        case 'electricity':
          path = '/electricity/purchase';
          payload = {
            'provider_id': serviceCode,
            'meter_number': accountNumber ?? '',
            'meter_type':
                (meterType ?? 'prepaid').toLowerCase() == 'postpaid' ? 2 : 1,
            'amount': amount,
            'phone': phone ?? '',
            'reference': requestId,
          };
          break;
        case 'cableTv':
        default:
          path = '/cable/purchase';
          payload = {
            'provider_id': serviceCode,
            'plan_id': planId ?? '',
            'smartcard': accountNumber ?? '',
            'phone': phone ?? '',
            'reference': requestId,
          };
          break;
      }

      try {
        final response = await _enqueuePairgateRequest(
          () => _client
              .post(
                _pairgateUri(path),
                headers: _pairgateHeaders,
                body: jsonEncode(payload),
              )
              .timeout(const Duration(seconds: 25)),
        );

        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final statusOk = (response.statusCode == 200 ||
                  response.statusCode == 202) &&
              (decoded['code'] == 200 ||
                  decoded['status']?.toString().toLowerCase() == 'success');
          final dataObj = decoded['data'] is Map<String, dynamic>
              ? decoded['data'] as Map<String, dynamic>
              : decoded;
          final ref =
              (dataObj['reference'] ?? dataObj['reference_code'] ?? requestId)
                  .toString();
          final token = (dataObj['pin'] ?? dataObj['token'])?.toString();
          final msg = (decoded['message'] ??
                  dataObj['message'] ??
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
        if (kDebugMode) debugPrint('VtuService._executePurchase(Pairgate) failed.');
        return VtuTransactionResult(
          success: false,
          transactionId: requestId,
          reference: requestId,
          message: 'Network error. Please check your connection and retry.',
        );
      }

      return VtuTransactionResult(
        success: false,
        transactionId: requestId,
        reference: requestId,
        message: 'Transaction failed. Please retry.',
      );
    }

    if (_backendUrl.trim().isEmpty ||
        !SecurityService.isAllowedEndpointUri(_backendUrl)) {
      return VtuTransactionResult(
        success: false,
        transactionId: requestId,
        reference: requestId,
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
          'idempotencyKey': requestId,
        }),
      ).timeout(const Duration(seconds: 20));

      final data = jsonDecode(response.body);

      if ((response.statusCode == 200 || response.statusCode == 202) && data['success'] == true) {
        return VtuTransactionResult(
          success: true,
          transactionId: data['transaction']?['id']?.toString() ?? data['transactionId']?.toString() ?? requestId,
          reference: data['reference']?.toString() ?? requestId,
          message: data['message'] ?? 'Transaction successful.',
          token: data['token'],
        );
      }

      return VtuTransactionResult(
        success: false,
        transactionId: requestId,
        reference: requestId,
        message: data['message'] ?? 'Transaction failed. Please retry.',
      );
    } catch (_) {
      if (kDebugMode) debugPrint('VtuService._executePurchase failed.');
      return VtuTransactionResult(
        success: false,
        transactionId: requestId,
        reference: requestId,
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
          VtuProvider.deriveSlug('${provider.code} ${provider.name}') == slug) {
        return provider;
      }
    }
    return null;
  }
}
