import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../models/BankingModels.dart';
import 'ApiService.dart';
import 'CoreBankingService.dart';
import 'SecureVaultService.dart';
import 'SecurityService.dart';

enum AppThemePreference { system, dark, light }

class BankingService extends ChangeNotifier {
  // Default theme set to Light Mode as requested
  AppThemePreference _themePreference = AppThemePreference.light;
  AppThemePreference get themePreference => _themePreference;

  ThemeMode get themeMode {
    switch (_themePreference) {
      case AppThemePreference.dark:
        return ThemeMode.dark;
      case AppThemePreference.light:
        return ThemeMode.light;
      case AppThemePreference.system:
        return ThemeMode.system;
    }
  }

  void setThemePreference(AppThemePreference pref) {
    _themePreference = pref;
    notifyListeners();
  }

  // Session & Identity
  bool _isLoggedIn = false;
  bool _requiresReauth = false;
  bool _requiresResumeUnlock = false;
  bool _suppressLifecycleLock = false;
  bool _isDemoSession = false;
  bool _hasProvisionedBankAccount = false;
  bool _hasRegisteredAccount = SecureVaultService.hasAccount;
  String _savedIdentifier = SecureVaultService.savedIdentifier;
  bool _isPinSet = SecureVaultService.isPinSet;
  bool _pinPromptShownThisSession = false;
  String _userFullName = '';
  String _userFirstName = '';
  String _userTag = '';
  String _userEmail = '';
  String _userAvatar = '';
  Uint8List? _userAvatarBytes;
  String _userPhone = '';
  String _userAddress = '';
  String _userDob = '';
  String _userGender = '';
  String _userBvn = '';
  String _userNin = '';
  String _nextOfKinName = '';
  String _nextOfKinRelationship = '';
  String _nextOfKinPhone = '';

  // Security & Preferences (salted iterated SHA-256 verifiers; never stored in plaintext)
  final String _secretSalt = SecurityService.generateSecureHex(16);
  late String _demoPasswordHash = SecurityService.hashSecret('DemoPass123!', _secretSalt);
  late String _transactionPinHash = SecurityService.hashSecret('1234', _secretSalt);
  final AuthRateLimiter loginRateLimiter = AuthRateLimiter(maxAttempts: 5);
  final AuthRateLimiter pinRateLimiter = AuthRateLimiter(maxAttempts: 5);
  bool _biometricsEnabled = SecureVaultService.biometricsEnabled;
  bool _softTokenEnabled = true;
  bool _hideBalancesByDefault = false;
  double _dailyTransferLimit = 5000000.0;
  double _singleTransactionLimit = 1000000.0;

  // KYC Tier & Utilization
  KycTierLevel _currentKycTier = KycTierLevel.tier1;
  double _todaySpentNgn = 0.0;

  // AI Invoicing (Free feature for all Tranzfa accounts)
  static const double aiProMonthlyFeeNgn = 0.0;
  final List<TranzfaInvoice> _invoices = [];

  bool get hasAiSubscription => true;
  String get aiPlanName => 'Free Plan';
  List<TranzfaInvoice> get invoices => List.unmodifiable(_invoices);

  Future<bool> activateAiSubscription({bool chargeBalance = false}) async {
    notifyListeners();
    return true;
  }

  void cancelAiSubscription() {
    notifyListeners();
  }

  String _symbolForCurrency(String currencyCode) {
    switch (currencyCode.toUpperCase()) {
      case 'USD':
      case 'USDC':
      case 'USDT':
      case 'USDE':
        return '\$';
      case 'EUR':
        return '€';
      case 'GBP':
        return '£';
      default:
        return '₦';
    }
  }

  void _prependTransaction({
    required String id,
    required String title,
    required String subtitle,
    required double amount,
    required String currencyCode,
    required bool isIncome,
    required RailType rail,
    required TransactionStatus status,
    required String speedMetric,
    required String category,
    String? accountId,
    DateTime? timestamp,
  }) {
    _transactions.removeWhere((t) => t.id == id);
    _transactions.insert(
      0,
      TransactionItem(
        id: id,
        recipientName: title,
        recipientTagOrIban: subtitle,
        amount: amount,
        currencyCode: currencyCode.toUpperCase(),
        currencySymbol: _symbolForCurrency(currencyCode),
        timestamp: timestamp ?? DateTime.now(),
        isIncome: isIncome,
        rail: rail,
        status: status,
        speedMetric: speedMetric,
        category: category,
        accountId: accountId ?? (_accounts.isNotEmpty ? _accounts.first.id : 'accNgnSavings'),
      ),
    );
  }

  Future<void> refreshProfileFromServer() async {
    if (_isDemoSession || !ApiService.hasLiveSession) return;
    final profile = await ApiService.fetchCurrentProfile();
    if (profile != null) {
      applyServerProfile(profile);
    }
  }

  Future<void> refreshTransactions() async {
    if (_isDemoSession || !ApiService.hasLiveSession) return;
    final rawList = await ApiService.fetchTransactions();
    if (rawList.isEmpty) return;

    final parsed = <TransactionItem>[];
    for (final m in rawList) {
      final ref = (m['reference'] ?? m['id'] ?? '').toString();
      if (ref.isEmpty) continue;
      final currency = (m['currency'] ?? 'NGN').toString().toUpperCase();
      final type = (m['type'] ?? 'DEBIT').toString().toUpperCase();
      final rawStatus = (m['status'] ?? 'COMPLETED').toString().toUpperCase();
      final rawCat = (m['category'] ?? 'TRANSFER').toString().toUpperCase();
      final title = (m['title'] ?? m['recipientName'] ?? 'Transaction').toString();
      final subtitle = [
        m['recipientBankName']?.toString(),
        m['recipientAccount']?.toString(),
        m['narration']?.toString(),
      ].where((s) => s != null && s.trim().isNotEmpty).take(2).join(' • ');

      final status = switch (rawStatus) {
        'PENDING' || 'PROCESSING' || 'HELD_FOR_REVIEW' => TransactionStatus.pending,
        'FAILED' || 'DECLINED' || 'REVERSED' => TransactionStatus.declined,
        _ => TransactionStatus.completed,
      };
      final category = switch (rawCat) {
        'INVOICE' => 'Invoice',
        'BILL_PAYMENT' => 'Bills',
        'GLOBAL_OFFRAMP' => 'Global Cash-Out',
        'GLOBAL_TRANSFER' => 'Global',
        'GLOBAL_CARD_SPEND' => 'Global Card',
        'STABLECOIN_WITHDRAWAL' => 'Stablecoin',
        'FX_SWAP' => 'FX Swap',
        'COLLECTION' => 'Gov & Tax',
        'SAVINGS' => 'Savings',
        'CARDLESS' => 'Cardless',
        _ => type == 'CREDIT' ? 'Credit' : 'Transfer',
      };

      parsed.add(
        TransactionItem(
          id: ref,
          recipientName: title,
          recipientTagOrIban: subtitle.isNotEmpty ? subtitle : category,
          amount: (m['amount'] as num?)?.toDouble() ?? 0.0,
          currencyCode: currency,
          currencySymbol: _symbolForCurrency(currency),
          timestamp: DateTime.tryParse(m['createdOn']?.toString() ?? '')?.toLocal() ??
              DateTime.now(),
          isIncome: type == 'CREDIT',
          rail: currency == 'NGN' ? RailType.interbankNip : RailType.international,
          status: status,
          speedMetric: type == 'ACTIVITY' ? 'Recorded' : 'Instant',
          category: category,
        ),
      );
    }

    final existingServerIds = parsed.map((e) => e.id).toSet();
    final localOnly = _transactions
        .where((tx) => !existingServerIds.contains(tx.id) && !tx.id.startsWith('TRX-901'))
        .toList();
    _transactions
      ..clear()
      ..addAll(parsed)
      ..addAll(localOnly);
    _transactions.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    notifyListeners();
  }

  void addInvoice(TranzfaInvoice invoice) {
    _invoices.insert(0, invoice);
    _prependTransaction(
      id: invoice.invoiceNumber,
      title: 'Invoice Created • ${invoice.invoiceNumber}',
      subtitle: '${invoice.customerName} • Awaiting Payment',
      amount: invoice.totalAmount,
      currencyCode: 'NGN',
      isIncome: false,
      rail: RailType.intraBank,
      status: TransactionStatus.pending,
      speedMetric: 'Invoice',
      category: 'Invoice',
    );
    if (!_isDemoSession && ApiService.hasLiveSession) {
      unawaited(ApiService.recordServerActivity(
        reference: invoice.invoiceNumber,
        title: 'Invoice Created • ${invoice.invoiceNumber}',
        subtitle: '${invoice.customerName} • Awaiting Payment',
        category: 'INVOICE',
        currency: 'NGN',
        amount: invoice.totalAmount,
        status: 'PENDING',
        recipientName: invoice.customerName,
      ));
    }
    notifyListeners();
  }

  bool settleInvoicePayment(String invoiceId, {String? payerName}) {
    final idx = _invoices.indexWhere((inv) => inv.id == invoiceId);
    if (idx < 0) return false;
    final inv = _invoices[idx];
    if (inv.status == 'PAID') return false;
    inv.status = 'PAID';
    final ngn = ngnAccounts.first;
    ngn.balance += inv.totalAmount;
    final ref = 'INV-${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}';
    _prependTransaction(
      id: ref,
      title: payerName?.isNotEmpty == true
          ? '$payerName (${inv.invoiceNumber})'
          : '${inv.customerName} • ${inv.invoiceNumber}',
      subtitle: 'Instant Invoice Settlement',
      amount: inv.totalAmount,
      currencyCode: 'NGN',
      isIncome: true,
      rail: RailType.intraBank,
      status: TransactionStatus.completed,
      speedMetric: 'Instant Pay',
      category: 'Invoice',
      accountId: ngn.id,
    );
    if (!_isDemoSession && ApiService.hasLiveSession) {
      unawaited(ApiService.recordServerActivity(
        reference: ref,
        title: 'Invoice Paid • ${inv.invoiceNumber}',
        subtitle: inv.customerName,
        category: 'INVOICE',
        currency: 'NGN',
        amount: inv.totalAmount,
        status: 'COMPLETED',
        recipientName: payerName ?? inv.customerName,
      ));
    }
    notifyListeners();
    return true;
  }

  bool get isLoggedIn => _isLoggedIn;
  bool get requiresReauth => _requiresReauth;
  bool get requiresResumeUnlock => _requiresResumeUnlock;
  bool get suppressLifecycleLock => _suppressLifecycleLock;
  bool get isDemoSession => _isDemoSession;
  bool get hasProvisionedBankAccount => _hasProvisionedBankAccount || _isDemoSession;
  bool get hasRegisteredAccount => _hasRegisteredAccount;
  String get savedIdentifier => _savedIdentifier;
  bool get isPinSet => _isPinSet;
  bool get pinPromptShownThisSession => _pinPromptShownThisSession;

  void markPinPromptShown() {
    _pinPromptShownThisSession = true;
  }

  void markServerPinSet(bool value) {
    _isPinSet = value;
    SecureVaultService.setPinSet(value);
    notifyListeners();
  }

  Future<void> rememberAuthenticatedAccount({
    required String identifier,
    required String fullName,
    String? password,
    bool biometricsEnabled = true,
    bool? isPinSet,
  }) async {
    _hasRegisteredAccount = true;
    _savedIdentifier = identifier.trim();
    _biometricsEnabled = biometricsEnabled;
    if (isPinSet != null) _isPinSet = isPinSet;
    await SecureVaultService.saveRegisteredAccount(
      identifier: _savedIdentifier,
      fullName: fullName,
      password: password,
      biometricsEnabled: biometricsEnabled,
      isPinSet: _isPinSet,
    );
    notifyListeners();
  }

  Future<void> forgetSavedAccount() async {
    _hasRegisteredAccount = false;
    _savedIdentifier = '';
    _isPinSet = false;
    await SecureVaultService.clearSavedAccount();
    notifyListeners();
  }

  void setSuppressLifecycleLock(bool value) {
    _suppressLifecycleLock = value;
  }

  /// Locks the currently open session with an in-place biometric/password overlay
  /// when minimized or idle, keeping navigation state and form inputs intact.
  void lockForResume() {
    if (!_isLoggedIn) return;
    _requiresResumeUnlock = true;
    _requiresReauth = true;
    notifyListeners();
  }

  /// Dismisses the resume lock overlay so the customer continues right where they stopped.
  void unlockResumedSession() {
    _requiresResumeUnlock = false;
    _requiresReauth = false;
    notifyListeners();
  }

  /// Explicit session lock back to login screen.
  void lockSessionForReauth() {
    if (!_isLoggedIn) return;
    _isLoggedIn = false;
    _requiresReauth = true;
    _requiresResumeUnlock = false;
    notifyListeners();
  }

  /// Unlocks a previously authenticated session after valid PIN/biometric reauth.
  void unlockReauthSession() {
    _isLoggedIn = true;
    _requiresReauth = false;
    _requiresResumeUnlock = false;
    notifyListeners();
  }
  String get userFullName => _userFullName;
  String get userFirstName => _userFirstName;
  String get userTag => _userTag;
  String get userEmail => _userEmail;
  String get userAvatar => _userAvatar;
  Uint8List? get userAvatarBytes => _userAvatarBytes;
  String get userPhone => _userPhone;
  String get userAddress => _userAddress;
  String get userDob => _userDob;
  String get userGender => _userGender;
  String get userBvn => _userBvn;
  String get userNin => _userNin;
  String get nextOfKinName => _nextOfKinName;
  String get nextOfKinRelationship => _nextOfKinRelationship;
  String get nextOfKinPhone => _nextOfKinPhone;

  bool verifyDemoPassword(String candidate) {
    if (loginRateLimiter.isLocked) return false;
    final ok = SecurityService.verifySecret(candidate, _secretSalt, _demoPasswordHash);
    if (ok) {
      loginRateLimiter.recordSuccess();
    } else {
      loginRateLimiter.recordFailure();
    }
    return ok;
  }

  bool verifyTransactionPin(String candidate) {
    if (pinRateLimiter.isLocked) return false;
    final trimmed = candidate.trim();
    if (!SecurityService.isValidPinFormat(trimmed)) {
      pinRateLimiter.recordFailure();
      return false;
    }
    final ok = SecurityService.verifySecret(trimmed, _secretSalt, _transactionPinHash);
    if (ok) {
      pinRateLimiter.recordSuccess();
    } else {
      pinRateLimiter.recordFailure();
    }
    return ok;
  }
  bool get biometricsEnabled => _biometricsEnabled;
  bool get softTokenEnabled => _softTokenEnabled;
  bool get hideBalancesByDefault => _hideBalancesByDefault;
  bool get isPrivacyEnabled => _hideBalancesByDefault;
  double get dailyTransferLimit => _dailyTransferLimit;
  double get singleTransactionLimit => _singleTransactionLimit;
  KycTierLevel get currentKycTier => _currentKycTier;
  double get todaySpentNgn => _todaySpentNgn;

  void updateUserAvatarBytes(Uint8List? bytes) {
    _userAvatarBytes = bytes;
    notifyListeners();
  }

  String? updateDemoPassword(String newPassword) {
    final trimmed = newPassword.trim();
    final err = SecurityService.passwordPolicyError(trimmed);
    if (err != null) return err;
    _demoPasswordHash = SecurityService.hashSecret(trimmed, _secretSalt);
    loginRateLimiter.recordSuccess();
    notifyListeners();
    return null;
  }

  void updatePersonalDetails({
    required String fullName,
    required String email,
    required String phone,
    required String address,
    required String nextOfKinName,
    required String nextOfKinRelationship,
    required String nextOfKinPhone,
  }) {
    _userFullName = SecurityService.sanitizeTextInput(fullName, maxLength: 80);
    _userFirstName = _userFullName.split(' ').first;
    _userEmail = SecurityService.sanitizeTextInput(email, maxLength: 100);
    _userPhone = SecurityService.sanitizeTextInput(phone, maxLength: 24);
    _userAddress = SecurityService.sanitizeTextInput(address, maxLength: 160);
    _nextOfKinName = SecurityService.sanitizeTextInput(nextOfKinName, maxLength: 80);
    _nextOfKinRelationship = SecurityService.sanitizeTextInput(nextOfKinRelationship, maxLength: 40);
    _nextOfKinPhone = SecurityService.sanitizeTextInput(nextOfKinPhone, maxLength: 24);
    notifyListeners();
  }

  void setBiometricsEnabled(bool enabled) {
    _biometricsEnabled = enabled;
    SecureVaultService.setBiometricsEnabled(enabled);
    notifyListeners();
  }

  void setSoftTokenEnabled(bool enabled) {
    _softTokenEnabled = enabled;
    notifyListeners();
  }

  void togglePrivacyMode([bool? forceState]) {
    _hideBalancesByDefault = forceState ?? !_hideBalancesByDefault;
    notifyListeners();
  }

  String? updateTransactionPin(String newPin) {
    final trimmed = newPin.trim();
    if (SecurityService.isWeakPin(trimmed)) {
      return 'Choose a stronger 4-digit PIN (avoid repeated or sequential digits like 1234).';
    }
    _transactionPinHash = SecurityService.hashSecret(trimmed, _secretSalt);
    _isPinSet = true;
    SecureVaultService.setPinSet(true);
    pinRateLimiter.recordSuccess();
    notifyListeners();
    return null;
  }

  void updateTransactionLimits({
    required double dailyLimit,
    required double singleLimit,
  }) {
    final maxAllowed = activeKycTierInfo.dailyLimit;
    _dailyTransferLimit = dailyLimit.clamp(50000.0, maxAllowed);
    _singleTransactionLimit =
        singleLimit.clamp(10000.0, _dailyTransferLimit);
    notifyListeners();
  }

  KycTierInfo get activeKycTierInfo => getKycTierInfo(_currentKycTier);

  KycTierInfo getKycTierInfo(KycTierLevel level) {
    switch (level) {
      case KycTierLevel.tier1:
        return KycTierInfo(
          level: KycTierLevel.tier1,
          title: 'Tier 1 • Savings Lite',
          badgeText: 'TIER 1',
          description:
              'Basic NUBAN account for instant local Naira transfers and airtime.',
          dailyLimit: 300000.00,
          singleLimit: 50000.00,
          maxBalance: 300000.00,
          requirements: const [
            'Full Legal Name & Date of Birth',
            'Nigerian Phone Number Verification',
            'Bank Verification Number (BVN)',
          ],
          perks: const [
            'NGN NUBAN Account',
            'Instant Interbank Transfers',
            'Airtime, Data & Utility Bills',
            'Tranzfa Savings & SafeLock Vaults',
          ],
          status: _currentKycTier == KycTierLevel.tier1
              ? KycVerificationStatus.verified
              : KycVerificationStatus.unverified,
        );
      case KycTierLevel.tier2:
        return KycTierInfo(
          level: KycTierLevel.tier2,
          title: 'Tier 2 • Standard Borderless',
          badgeText: 'TIER 2 VERIFIED',
          description:
              'Higher Naira limits, Global USD/EUR/GBP accounts, debit cards, and Tranzfa Grow.',
          dailyLimit: 5000000.00,
          singleLimit: 1000000.00,
          maxBalance: 10000000.00,
          requirements: const [
            'NIN Verification',
            'Valid Government ID (Passport / Driver License)',
            'Selfie Liveness Verification',
          ],
          perks: const [
            '₦5,000,000 Daily Transfer Limit',
            'Global USD, EUR & GBP Virtual Accounts',
            'Verve, Mastercard & Virtual Cards',
            'Tranzfa Grow & Stablecoin Wallets',
          ],
          status: _currentKycTier.index >= KycTierLevel.tier2.index
              ? KycVerificationStatus.verified
              : KycVerificationStatus.unverified,
        );
      case KycTierLevel.tier3:
        return KycTierInfo(
          level: KycTierLevel.tier3,
          title: 'Tier 3 • Priority Borderless',
          badgeText: 'TIER 3 UNLIMITED',
          description:
              'Unrestricted account limits, Priority global wires, Private Vault, and bulk payouts.',
          dailyLimit: 50000000.00,
          singleLimit: 10000000.00,
          maxBalance: -1,
          requirements: const [
            'Proof of Address (Utility Bill / Bank Statement)',
            'Biometric Verification & Specimen Signature',
            'Source of Income Declaration',
          ],
          perks: const [
            'Unlimited Account Balance',
            '₦50,000,000 Daily Transfer Cap',
            'Global FX & Private Vault Protection',
            'Dedicated Tranzfa Concierge Support',
          ],
          status: _currentKycTier == KycTierLevel.tier3
              ? KycVerificationStatus.verified
              : KycVerificationStatus.unverified,
        );
    }
  }

  List<KycTierInfo> get allKycTiers => [
        getKycTierInfo(KycTierLevel.tier1),
        getKycTierInfo(KycTierLevel.tier2),
        getKycTierInfo(KycTierLevel.tier3),
      ];

  void upgradeKycTier(KycTierLevel newTier) {}

  // Multi-Currency & Retail NGN Accounts
  String _selectedAccountId = 'accNgnSavings';
  String _selectedCurrencyCode = 'NGN';
  String get selectedAccountId => _selectedAccountId;
  String get selectedCurrencyCode => _selectedCurrencyCode;

  List<CurrencyAccount> _accounts = _defaultEmptyAccounts();

  static List<CurrencyAccount> _defaultEmptyAccounts() => [
        CurrencyAccount(
          id: 'accNgnSavings',
          code: 'NGN',
          name: 'Savings Account',
          symbol: '₦',
          flag: '🇳🇬',
          balance: 0.0,
          type: AccountType.savings,
          accountNumber: '',
          routingOrIban: 'Individual Savings',
        ),
        CurrencyAccount(
          id: 'accUsd',
          code: 'USD',
          name: 'US Dollar Global',
          symbol: '\$',
          flag: '🇺🇸',
          balance: 0.0,
          type: AccountType.fiat,
          accountNumber: '',
          routingOrIban: 'ACH & Wire',
        ),
        CurrencyAccount(
          id: 'accEur',
          code: 'EUR',
          name: 'Euro SEPA',
          symbol: '€',
          flag: '🇪🇺',
          balance: 0.0,
          type: AccountType.fiat,
          accountNumber: '',
          routingOrIban: 'SEPA IBAN',
        ),
        CurrencyAccount(
          id: 'accGbp',
          code: 'GBP',
          name: 'British Pound',
          symbol: '£',
          flag: '🇬🇧',
          balance: 0.0,
          type: AccountType.fiat,
          accountNumber: '',
          routingOrIban: 'Faster Payments',
        ),
        CurrencyAccount(
          id: 'accUsdc',
          code: 'USDC',
          name: 'USD Coin',
          symbol: '\$',
          flag: '💵',
          balance: 0.0,
          type: AccountType.stablecoin,
          accountNumber: '',
          routingOrIban: 'Solana • Base',
        ),
        CurrencyAccount(
          id: 'accUsdt',
          code: 'USDT',
          name: 'Tether USD',
          symbol: '\$',
          flag: '₮',
          balance: 0.0,
          type: AccountType.stablecoin,
          accountNumber: '',
          routingOrIban: 'Solana • Polygon',
        ),
      ];

  List<CurrencyAccount> get accounts => List.unmodifiable(_accounts);
  List<CurrencyAccount> get ngnAccounts => _accounts
      .where((a) => a.type == AccountType.savings || a.type == AccountType.current)
      .toList();
  List<CurrencyAccount> get globalFiatAccounts =>
      _accounts.where((a) => a.type == AccountType.fiat).toList();
  List<CurrencyAccount> get stablecoinAccounts =>
      _accounts.where((a) => a.type == AccountType.stablecoin).toList();

  CurrencyAccount get activeAccount => _accounts.firstWhere(
        (acc) => acc.id == _selectedAccountId,
        orElse: () => _accounts.first,
      );

  double get totalPortfolioNgnEquivalent {
    double total = 0.0;
    for (final acc in _accounts) {
      total += acc.balance * getExchangeRate(acc.code, 'NGN');
    }
    return total;
  }

  void setSelectedAccountId(String accountId) {
    final idx = _accounts.indexWhere((a) => a.id == accountId);
    if (idx >= 0) {
      _selectedAccountId = accountId;
      _selectedCurrencyCode = _accounts[idx].code;
      notifyListeners();
    }
  }

  void setSelectedCurrency(String code) {
    final match = _accounts.where((a) => a.code == code).toList();
    if (match.isNotEmpty) {
      _selectedAccountId = match.first.id;
    }
    _selectedCurrencyCode = code;
    notifyListeners();
  }

  // Global Virtual Banking Details
  GlobalBankDetails _globalBankDetails = const GlobalBankDetails(
    usdAccountNumber: '',
    usdRoutingNumber: '',
    usdBankName: 'Not provisioned',
    usdSwiftCode: '',
    eurIban: '',
    eurBicSwift: '',
    eurBankName: 'Not provisioned',
    gbpAccountNumber: '',
    gbpSortCode: '',
    gbpBankName: 'Not provisioned',
    beneficiaryName: '',
  );

  GlobalBankDetails get globalBankDetails => _globalBankDetails;

  GlobalDashboardData _globalDashboard = GlobalDashboardData(
    userId: '',
    accountHolderName: '',
    status: 'NOT_PROVISIONED',
    totalUsdEquivalent: 0.0,
    availableBalanceUsd: 0.0,
    pendingBalanceUsd: 0.0,
    usdAccountBalance: 0.0,
    stablecoinBalanceTotal: 0.0,
    stablecoins: [],
    localEquivalent: LocalEquivalentItem(
      code: 'NGN',
      symbol: '₦',
      amount: 0.0,
      rate: 1580.0,
    ),
  );

  GlobalDashboardData get globalDashboard => _globalDashboard;

  final List<SupportedGlobalAsset> _globalAssets = [
    SupportedGlobalAsset(
      code: 'USD',
      name: 'US Dollar Global',
      symbol: '\$',
      type: 'FIAT',
      isEnabled: true,
    ),
    SupportedGlobalAsset(
      code: 'EUR',
      name: 'Euro SEPA',
      symbol: '€',
      type: 'FIAT',
      isEnabled: true,
    ),
    SupportedGlobalAsset(
      code: 'GBP',
      name: 'British Pound',
      symbol: '£',
      type: 'FIAT',
      isEnabled: true,
    ),
    SupportedGlobalAsset(
      code: 'USDC',
      name: 'USD Coin Digital Dollar',
      symbol: '\$',
      type: 'STABLECOIN',
      isEnabled: true,
    ),
    SupportedGlobalAsset(
      code: 'USDT',
      name: 'Tether USD Digital Dollar',
      symbol: '\$',
      type: 'STABLECOIN',
      isEnabled: true,
    ),
    SupportedGlobalAsset(
      code: 'USDe',
      name: 'Ethena USDe Digital Dollar',
      symbol: '\$',
      type: 'STABLECOIN',
      isEnabled: true,
    ),
    SupportedGlobalAsset(
      code: 'NGN',
      name: 'Nigerian Naira',
      symbol: '₦',
      type: 'FIAT',
      isEnabled: true,
    ),
  ];

  List<SupportedGlobalAsset> get globalAssets => _globalAssets;

  final List<SupportedBlockchainNetwork> _globalNetworks = [
    SupportedBlockchainNetwork(
      networkId: 'solana',
      name: 'Solana (SPL)',
      isEnabled: true,
      feeUsd: 0.10,
      warningMessage: 'Only send supported SPL tokens on Solana.',
    ),
    SupportedBlockchainNetwork(
      networkId: 'tron',
      name: 'Tron (TRC-20)',
      isEnabled: true,
      feeUsd: 0.50,
      warningMessage: 'Most widely used African USDT rail. Verify T-address first.',
    ),
    SupportedBlockchainNetwork(
      networkId: 'base',
      name: 'Base Layer 2',
      isEnabled: true,
      feeUsd: 0.05,
      warningMessage: 'Fast low-fee Base EVM network.',
    ),
    SupportedBlockchainNetwork(
      networkId: 'polygon',
      name: 'Polygon PoS',
      isEnabled: true,
      feeUsd: 0.05,
      warningMessage: 'Ensure destination supports Polygon PoS tokens.',
    ),
    SupportedBlockchainNetwork(
      networkId: 'ethereum',
      name: 'Ethereum (ERC20)',
      isEnabled: true,
      feeUsd: 2.50,
      warningMessage: 'Requires ERC20 gas confirmation.',
    ),
  ];

  List<SupportedBlockchainNetwork> get globalNetworks => _globalNetworks;

  double getExchangeRate(String from, String to) {
    if (from == to) return 1.0;
    const usdPerUnit = {
      'USD': 1.0,
      'USDC': 1.0,
      'USDT': 1.0,
      'USDe': 1.0,
      'EUR': 1.09,
      'GBP': 1.27,
      'NGN': 1.0 / 1580.0,
    };
    final fromUsd = usdPerUnit[from] ?? 1.0;
    final toUsd = usdPerUnit[to] ?? 1.0;
    return fromUsd / toUsd;
  }

  Future<void> refreshGlobalDashboard() async {
    final res = await ApiService.fetchGlobalDashboard();
    if (res['success'] == true && res['data'] != null) {
      final d = res['data'];
      final List<dynamic> rawCoins = d['stablecoins'] ?? [];
      final localEq = d['localEquivalent'] ?? {};

      _globalDashboard = GlobalDashboardData(
        userId: d['userId']?.toString() ?? 'usr_001',
        accountHolderName: d['accountHolderName']?.toString() ?? _userFullName,
        status: d['status']?.toString() ?? 'ACTIVE',
        totalUsdEquivalent:
            (d['totalUsdEquivalent'] as num?)?.toDouble() ?? 0.0,
        availableBalanceUsd:
            (d['availableBalanceUsd'] as num?)?.toDouble() ?? 0.0,
        pendingBalanceUsd:
            (d['pendingBalanceUsd'] as num?)?.toDouble() ?? 0.0,
        usdAccountBalance:
            (d['usdAccountBalance'] as num?)?.toDouble() ?? 0.0,
        stablecoinBalanceTotal:
            (d['stablecoinBalanceTotal'] as num?)?.toDouble() ?? 0.0,
        stablecoins: rawCoins
            .map(
              (c) => StablecoinBalanceItem(
                code: c['code']?.toString() ?? 'USDC',
                name: c['name']?.toString() ?? 'USD Coin',
                balance: (c['balance'] as num?)?.toDouble() ?? 0.0,
                symbol: c['symbol']?.toString() ?? '\$',
              ),
            )
            .toList(),
        localEquivalent: LocalEquivalentItem(
          code: localEq['code']?.toString() ?? 'NGN',
          symbol: localEq['symbol']?.toString() ?? '₦',
          amount: (localEq['amount'] as num?)?.toDouble() ?? 0.0,
          rate: (localEq['rate'] as num?)?.toDouble() ?? 1580.0,
        ),
      );
      _setAccountBalanceByCode(
        'USD',
        (d['usdAccountBalance'] as num?)?.toDouble() ?? 0.0,
      );
      _setAccountBalanceByCode(
        'EUR',
        (d['eurAccountBalance'] as num?)?.toDouble() ?? 0.0,
      );
      _setAccountBalanceByCode(
        'GBP',
        (d['gbpAccountBalance'] as num?)?.toDouble() ?? 0.0,
      );
      for (final c in _globalDashboard.stablecoins) {
        _setAccountBalanceByCode(c.code, c.balance);
      }
      notifyListeners();
    }
  }

  final Map<String, FxQuoteItem> _demoQuotes = {};

  Future<FxQuoteItem?> requestFxQuote({
    required String sourceCurrency,
    required String destinationCurrency,
    required double amount,
  }) async {
    if (!_isDemoSession && ApiService.baseUrl.trim().isNotEmpty) {
      final res = await ApiService.requestFxQuote(
        sourceCurrency: sourceCurrency,
        destinationCurrency: destinationCurrency,
        amount: amount,
      );
      if (res['success'] == true && res['quote'] != null) {
        final q = res['quote'];
        return FxQuoteItem(
          quoteId: q['quoteId'],
          sourceCurrency: q['sourceCurrency'],
          destinationCurrency: q['destinationCurrency'],
          sourceAmount: (q['sourceAmount'] as num).toDouble(),
          destinationAmount: (q['destinationAmount'] as num).toDouble(),
          exchangeRate: (q['exchangeRate'] as num).toDouble(),
          fee: (q['fee'] as num).toDouble(),
          spread: q['spread'] ?? '0.2%',
          expiresAt: DateTime.tryParse(q['expiresAt'] ?? '') ??
              DateTime.now().add(const Duration(seconds: 60)),
          status: q['status'] ?? 'ACTIVE',
        );
      }
    }

    if (!_isDemoSession || amount <= 0) return null;
    final rate = getExchangeRate(sourceCurrency, destinationCurrency);
    final quoteId = 'QT-${DateTime.now().millisecondsSinceEpoch}';
    final quote = FxQuoteItem(
      quoteId: quoteId,
      sourceCurrency: sourceCurrency,
      destinationCurrency: destinationCurrency,
      sourceAmount: amount,
      destinationAmount: amount * rate,
      exchangeRate: rate,
      fee: 0.0,
      spread: '0.25% Demo',
      expiresAt: DateTime.now().add(const Duration(seconds: 60)),
      status: 'ACTIVE',
    );
    _demoQuotes[quoteId] = quote;
    return quote;
  }

  Future<bool> executeFxConversion(
    String quoteId, {
    required String pin,
  }) async {
    if (!SecurityService.isValidPinFormat(pin)) return false;
    final liveEndpoint = ApiService.baseUrl.trim().isNotEmpty ||
        ApiService.authBaseUrl.trim().isNotEmpty;
    if (!_isDemoSession && liveEndpoint) {
      final res = await ApiService.executeFxConversion(
        quoteId: quoteId,
        pin: pin.trim(),
      );
      if (res['success'] == true) {
        _prependTransaction(
          id: res['reference']?.toString() ?? quoteId,
          title:
              'FX Convert (${res['sourceCurrency'] ?? 'FX'} → ${res['destinationCurrency'] ?? 'NGN'})',
          subtitle: 'Completed FX Swap',
          amount: (res['destinationAmount'] as num?)?.toDouble() ?? 0.0,
          currencyCode: (res['destinationCurrency'] ?? 'USD').toString(),
          isIncome: true,
          rail: RailType.international,
          status: TransactionStatus.completed,
          speedMetric: 'Instant FX',
          category: 'FX Swap',
        );
        unawaited(refreshGlobalDashboard());
        unawaited(refreshTransactions());
        unawaited(refreshProfileFromServer());
        notifyListeners();
        return true;
      }
      return false;
    }

    if (!verifyTransactionPin(pin)) return false;
    final quote = _demoQuotes.remove(quoteId);
    if (quote == null || !_isDemoSession) return false;
    if (!quote.sourceAmount.isFinite || quote.sourceAmount <= 0) return false;
    final srcIdx =
        _accounts.indexWhere((a) => a.code == quote.sourceCurrency);
    final dstIdx =
        _accounts.indexWhere((a) => a.code == quote.destinationCurrency);
    if (srcIdx < 0 || dstIdx < 0) return false;
    if (_accounts[srcIdx].balance < quote.sourceAmount) return false;

    _accounts[srcIdx].balance -= quote.sourceAmount;
    _accounts[dstIdx].balance += quote.destinationAmount;
    _transactions.insert(
      0,
      TransactionItem(
        id: quote.quoteId,
        recipientName:
            'FX Convert (${quote.sourceCurrency} → ${quote.destinationCurrency})',
        recipientTagOrIban:
            'Rate ${quote.exchangeRate.toStringAsFixed(2)}',
        amount: quote.sourceAmount,
        currencyCode: quote.sourceCurrency,
        currencySymbol: _accounts[srcIdx].symbol,
        timestamp: DateTime.now(),
        isIncome: false,
        rail: RailType.international,
        status: TransactionStatus.completed,
        speedMetric: 'Instant FX',
        category: 'FX Swap',
        accountId: _accounts[srcIdx].id,
      ),
    );
    notifyListeners();
    return true;
  }

  Future<Map<String, dynamic>> executeGlobalTransfer({
    required String recipientType,
    required String recipient,
    required double amount,
    required String currency,
    String network = 'solana',
    Map<String, dynamic>? bankDetails,
    String memo = '',
    String? pin,
  }) async {
    if (amount <= 0 || !amount.isFinite) {
      return {'success': false, 'message': 'Enter a valid transfer amount.'};
    }
    final safeRecipient = SecurityService.sanitizeTextInput(recipient, maxLength: 80);
    final safeMemo = SecurityService.sanitizeTextInput(memo, maxLength: 80);
    if (safeRecipient.isEmpty) {
      return {'success': false, 'message': 'Beneficiary details are required.'};
    }
    if (pin != null && !verifyTransactionPin(pin)) {
      return {
        'success': false,
        'message': pinRateLimiter.isLocked
            ? 'PIN temporarily locked due to failed attempts. Wait ${pinRateLimiter.remainingCooldown().inSeconds}s.'
            : 'Incorrect transaction PIN.',
      };
    }
    final liveEndpoint = ApiService.baseUrl.trim().isNotEmpty ||
        ApiService.authBaseUrl.trim().isNotEmpty;
    if (!_isDemoSession && liveEndpoint) {
      final res = await ApiService.executeGlobalTransfer(
        recipientType: recipientType,
        recipient: safeRecipient,
        amount: amount,
        currency: currency,
        network: network,
        bankDetails: bankDetails,
        memo: safeMemo,
      );
      if (res['success'] == true) {
        _prependTransaction(
          id: res['reference']?.toString() ??
              SecurityService.generateIdempotencyKey('GLB').toUpperCase(),
          title: safeRecipient,
          subtitle: '$currency Global Wire',
          amount: amount,
          currencyCode: currency,
          isIncome: false,
          rail: RailType.international,
          status: TransactionStatus.completed,
          speedMetric: 'SWIFT / Rail',
          category: 'Global',
        );
        unawaited(refreshGlobalDashboard());
        unawaited(refreshTransactions());
        notifyListeners();
      }
      return res;
    }

    if (!_isDemoSession) {
      return {'success': false, 'message': 'Global transfer server not configured.'};
    }
    final accIdx = _accounts.indexWhere((a) => a.code == currency);
    if (accIdx < 0 || _accounts[accIdx].balance < amount) {
      return {'success': false, 'message': 'Insufficient $currency balance.'};
    }
    _accounts[accIdx].balance -= amount;
    final ref = SecurityService.generateIdempotencyKey('GLB').toUpperCase();
    _transactions.insert(
      0,
      TransactionItem(
        id: ref,
        recipientName: safeRecipient,
        recipientTagOrIban: '$currency Global Transfer',
        amount: amount,
        currencyCode: currency,
        currencySymbol: _accounts[accIdx].symbol,
        timestamp: DateTime.now(),
        isIncome: false,
        rail: RailType.international,
        status: TransactionStatus.completed,
        speedMetric: 'SWIFT / Rail',
        category: 'Global',
        accountId: _accounts[accIdx].id,
      ),
    );
    notifyListeners();
    return {'success': true, 'reference': ref};
  }

  double _globalCashbackUsd = 0.0;
  int _globalRewardPoints = 0;

  double get globalCashbackUsd => _globalCashbackUsd;
  int get globalRewardPoints => _globalRewardPoints;

  Future<Map<String, dynamic>> executeNairaOfframp({
    required String sourceAsset,
    required double amount,
    required String pin,
    String settlementTarget = 'WALLET',
    String? destinationBankCode,
    String? destinationBankName,
    String? destinationAccountNumber,
    String? destinationAccountName,
  }) async {
    if (!amount.isFinite || amount < 1.0) {
      return {'success': false, 'message': 'Minimum cash-out amount is \$1.00.'};
    }
    if (!SecurityService.isValidPinFormat(pin)) {
      return {'success': false, 'message': 'Enter a valid 4-digit PIN.'};
    }
    final cleanTarget = settlementTarget.trim().toUpperCase();
    if (cleanTarget == 'BANK') {
      if (destinationAccountNumber == null ||
          !RegExp(r'^\d{10}$').hasMatch(destinationAccountNumber.trim())) {
        return {'success': false, 'message': 'Enter a valid 10-digit Nigerian account number.'};
      }
      if (destinationBankName == null || destinationBankName.trim().isEmpty) {
        return {'success': false, 'message': 'Select a destination Nigerian bank.'};
      }
    }

    final liveEndpoint = ApiService.baseUrl.trim().isNotEmpty ||
        ApiService.authBaseUrl.trim().isNotEmpty;
    if (!_isDemoSession && liveEndpoint) {
      final res = await ApiService.executeGlobalOfframp(
        sourceAsset: sourceAsset,
        amount: amount,
        pin: pin,
        settlementTarget: cleanTarget,
        destinationBankCode: destinationBankCode,
        destinationBankName: destinationBankName,
        destinationAccountNumber: destinationAccountNumber,
        destinationAccountName: destinationAccountName,
      );
      if (res['success'] == true) {
        final ngnCredit = (res['destinationAmount'] as num?)?.toDouble() ?? 0.0;
        if (cleanTarget == 'WALLET' && ngnCredit > 0 && _accounts.isNotEmpty) {
          _accounts.first.balance += ngnCredit;
        }
        _prependTransaction(
          id: res['reference']?.toString() ?? 'OFR-LIVE',
          title: cleanTarget == 'WALLET'
              ? 'Cash Out ($sourceAsset → NGN Wallet)'
              : (destinationAccountName?.trim().isNotEmpty == true
                  ? destinationAccountName!.trim()
                  : destinationBankName ?? 'Nigerian Bank Payout'),
          subtitle: cleanTarget == 'WALLET'
              ? 'Tranzfa Naira Wallet'
              : '${destinationBankName ?? 'Bank'} • ${destinationAccountNumber ?? ''}',
          amount: ngnCredit > 0 ? ngnCredit : amount,
          currencyCode: ngnCredit > 0 ? 'NGN' : sourceAsset.toUpperCase(),
          isIncome: cleanTarget == 'WALLET',
          rail: RailType.interbankNip,
          status: TransactionStatus.completed,
          speedMetric: 'Instant Off-Ramp',
          category: 'Global Cash-Out',
        );
        unawaited(refreshGlobalDashboard());
        unawaited(refreshTransactions());
        unawaited(refreshProfileFromServer());
        notifyListeners();
      }
      return res;
    }

    if (!_isDemoSession) {
      return {'success': false, 'message': 'Global off-ramp requires live session or demo login.'};
    }
    if (!verifyTransactionPin(pin)) {
      return {
        'success': false,
        'message': pinRateLimiter.isLocked
            ? 'PIN temporarily locked. Wait ${pinRateLimiter.remainingCooldown().inSeconds}s.'
            : 'Incorrect transaction PIN.',
      };
    }

    final srcIdx = _accounts.indexWhere((a) => a.code == sourceAsset.toUpperCase());
    if (srcIdx < 0 || _accounts[srcIdx].balance < amount) {
      return {'success': false, 'message': 'Insufficient $sourceAsset balance.'};
    }

    final rate = getExchangeRate(sourceAsset.toUpperCase(), 'NGN');
    final netNgn = double.parse((amount * rate * 0.9975).toStringAsFixed(2));
    final ref = 'OFR-${DateTime.now().millisecondsSinceEpoch.toString().substring(5)}';
    _accounts[srcIdx].balance -= amount;
    if (cleanTarget == 'WALLET' && _accounts.isNotEmpty) {
      _accounts.first.balance += netNgn;
    }

    final destLabel = cleanTarget == 'WALLET'
        ? 'Tranzfa Naira Wallet'
        : '${destinationBankName ?? 'Nigerian Bank'} • ${destinationAccountNumber ?? ''}';

    _transactions.insert(
      0,
      TransactionItem(
        id: ref,
        recipientName: cleanTarget == 'WALLET'
            ? 'Cash Out ($sourceAsset → NGN Wallet)'
            : (destinationAccountName?.trim().isNotEmpty == true
                ? destinationAccountName!.trim()
                : destinationBankName ?? 'Nigerian Bank Payout'),
        recipientTagOrIban: destLabel,
        amount: netNgn,
        currencyCode: 'NGN',
        currencySymbol: '₦',
        timestamp: DateTime.now(),
        isIncome: cleanTarget == 'WALLET',
        rail: RailType.interbankNip,
        status: TransactionStatus.completed,
        speedMetric: 'Instant Off-Ramp',
        category: 'Global Cash-Out',
        accountId: _accounts.isNotEmpty ? _accounts.first.id : 'accNgnSavings',
      ),
    );
    notifyListeners();
    return {
      'success': true,
      'reference': ref,
      'sourceAsset': sourceAsset.toUpperCase(),
      'sourceAmount': amount,
      'destinationCurrency': 'NGN',
      'destinationAmount': netNgn,
      'exchangeRate': rate,
      'settlementTarget': cleanTarget,
      'recipientBank': destinationBankName ?? 'Tranzfa Naira Wallet',
      'recipientAccount': destinationAccountNumber ?? _accounts.first.accountNumber,
    };
  }

  Future<Map<String, dynamic>> authorizeGlobalCardSpend({
    required String merchantName,
    required double amountUsd,
    String fundingAsset = 'USDC',
    String cardId = 'cardVisaIntl',
    String? pin,
  }) async {
    final cleanMerchant = SecurityService.sanitizeTextInput(merchantName, maxLength: 60);
    if (cleanMerchant.isEmpty || !amountUsd.isFinite || amountUsd <= 0) {
      return {'success': false, 'message': 'Enter merchant name and valid USD amount.'};
    }

    final liveEndpoint = ApiService.baseUrl.trim().isNotEmpty ||
        ApiService.authBaseUrl.trim().isNotEmpty;
    final cleanAsset = fundingAsset.trim().toUpperCase();

    if (!_isDemoSession && liveEndpoint) {
      final res = await ApiService.executeCardSpendAuthorization(
        merchantName: cleanMerchant,
        amount: amountUsd,
        fundingAsset: cleanAsset,
        pin: pin,
      );
      if (res['success'] == true) {
        final cashback = (res['cashbackEarned'] as num?)?.toDouble() ?? (amountUsd * 0.02);
        final pts = (res['rewardPoints'] as num?)?.toInt() ?? (amountUsd * 10).round();
        _globalCashbackUsd = double.parse((_globalCashbackUsd + cashback).toStringAsFixed(2));
        _globalRewardPoints += pts;
        final cIdx = _cards.indexWhere((c) => c.id == cardId);
        if (cIdx >= 0) {
          _cards[cIdx].currentSpent += amountUsd;
          _cards[cIdx].cashbackBalanceUsd += cashback;
          _cards[cIdx].rewardPoints += pts;
        }
        _prependTransaction(
          id: res['reference']?.toString() ?? 'CRD-LIVE',
          title: cleanMerchant,
          subtitle: 'Global Visa • Funded by $cleanAsset',
          amount: amountUsd,
          currencyCode: cleanAsset,
          isIncome: false,
          rail: RailType.international,
          status: TransactionStatus.completed,
          speedMetric: '+2% Cashback',
          category: 'Global Card',
        );
        unawaited(refreshGlobalDashboard());
        unawaited(refreshTransactions());
        notifyListeners();
      }
      return res;
    }

    if (!_isDemoSession) {
      return {'success': false, 'message': 'Global card spend requires live or demo session.'};
    }
    if (pin != null && pin.isNotEmpty && !verifyTransactionPin(pin)) {
      return {'success': false, 'message': 'Incorrect transaction PIN.'};
    }

    final srcIdx = _accounts.indexWhere((a) => a.code == cleanAsset);
    if (srcIdx < 0 || _accounts[srcIdx].balance < amountUsd) {
      return {'success': false, 'message': 'Insufficient $cleanAsset balance.'};
    }

    _accounts[srcIdx].balance -= amountUsd;
    final cashback = double.parse((amountUsd * 0.02).toStringAsFixed(2));
    final pts = (amountUsd * 10).round().clamp(1, 1000000);
    _globalCashbackUsd = double.parse((_globalCashbackUsd + cashback).toStringAsFixed(2));
    _globalRewardPoints += pts;

    final cIdx = _cards.indexWhere((c) => c.id == cardId);
    if (cIdx >= 0) {
      _cards[cIdx].currentSpent += amountUsd;
      _cards[cIdx].cashbackBalanceUsd += cashback;
      _cards[cIdx].rewardPoints += pts;
    }

    final ref = 'CRD-${DateTime.now().millisecondsSinceEpoch.toString().substring(5)}';
    _transactions.insert(
      0,
      TransactionItem(
        id: ref,
        recipientName: cleanMerchant,
        recipientTagOrIban: 'Global Visa • Funded by $cleanAsset',
        amount: amountUsd,
        currencyCode: cleanAsset,
        currencySymbol: '\$',
        timestamp: DateTime.now(),
        isIncome: false,
        rail: RailType.international,
        status: TransactionStatus.completed,
        speedMetric: '+2% Cashback',
        category: 'Global Card',
        accountId: _accounts[srcIdx].id,
      ),
    );
    notifyListeners();
    return {
      'success': true,
      'reference': ref,
      'merchantName': cleanMerchant,
      'fundingAsset': cleanAsset,
      'amount': amountUsd,
      'cashbackEarned': cashback,
      'rewardPoints': pts,
      'remainingBalance': _accounts[srcIdx].balance,
    };
  }

  Future<Map<String, dynamic>> executeStablecoinWithdrawal({
    required String asset,
    required String network,
    required String walletAddress,
    required double amount,
  }) async {
    final liveEndpoint = ApiService.baseUrl.trim().isNotEmpty ||
        ApiService.authBaseUrl.trim().isNotEmpty;
    if (!_isDemoSession && liveEndpoint) {
      final res = await ApiService.executeStablecoinWithdrawal(
        asset: asset,
        network: network,
        walletAddress: walletAddress,
        amount: amount,
      );
      if (res['success'] == true) {
        _prependTransaction(
          id: res['reference']?.toString() ??
              'DIG-${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}',
          title: 'On-Chain Send ($asset)',
          subtitle:
              '$network • ${walletAddress.length > 10 ? walletAddress.substring(0, 10) : walletAddress}...',
          amount: amount,
          currencyCode: asset,
          isIncome: false,
          rail: RailType.international,
          status: TransactionStatus.completed,
          speedMetric: network,
          category: 'Stablecoin',
        );
        unawaited(refreshGlobalDashboard());
        unawaited(refreshTransactions());
        notifyListeners();
      }
      return res;
    }

    if (!_isDemoSession) {
      return {
        'success': false,
        'message': 'Digital dollar withdrawal service is offline.',
      };
    }
    final accIdx = _accounts.indexWhere((a) => a.code == asset);
    if (accIdx < 0 || _accounts[accIdx].balance < amount) {
      return {'success': false, 'message': 'Insufficient $asset balance.'};
    }
    _accounts[accIdx].balance -= amount;
    final ref = 'DIG-${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}';
    _transactions.insert(
      0,
      TransactionItem(
        id: ref,
        recipientName: 'On-Chain Send ($asset)',
        recipientTagOrIban: '$network • ${walletAddress.length > 10 ? walletAddress.substring(0, 10) : walletAddress}...',
        amount: amount,
        currencyCode: asset,
        currencySymbol: '\$',
        timestamp: DateTime.now(),
        isIncome: false,
        rail: RailType.international,
        status: TransactionStatus.completed,
        speedMetric: network,
        category: 'Stablecoin',
        accountId: _accounts[accIdx].id,
      ),
    );
    notifyListeners();
    return {'success': true, 'reference': ref};
  }

  // Tranzfa Shield Security
  final TranzfaSecuritySettings _tranzfaSecurity = TranzfaSecuritySettings(
    isAntiFraudShieldActive: true,
    isShakeToHideActive: true,
    isBiometricsForVaultRequired: true,
  );

  TranzfaSecuritySettings get tranzfaSecurity => _tranzfaSecurity;

  void updateTranzfaSecuritySettings({
    bool? isAntiFraudShieldActive,
    bool? isShakeToHideActive,
    bool? isBiometricsForVaultRequired,
    String? vaultPin,
  }) {
    if (isAntiFraudShieldActive != null) {
      _tranzfaSecurity.isAntiFraudShieldActive = isAntiFraudShieldActive;
    }
    if (isShakeToHideActive != null) {
      _tranzfaSecurity.isShakeToHideActive = isShakeToHideActive;
    }
    if (isBiometricsForVaultRequired != null) {
      _tranzfaSecurity.isBiometricsForVaultRequired = isBiometricsForVaultRequired;
    }
    if (vaultPin != null && vaultPin.trim().isNotEmpty) {
      updateTransactionPin(vaultPin);
    }
    notifyListeners();
  }

  // Cards (Verve / Naira Mastercard / Virtual Cards)
  final List<TranzfaCard> _cards = [];
  List<TranzfaCard> get cards => List.unmodifiable(_cards);

  void addCard(TranzfaCard card) {
    _cards.insert(0, card);
    notifyListeners();
  }

  void toggleCardFreeze(String cardId) {
    final index = _cards.indexWhere((c) => c.id == cardId);
    if (index != -1) {
      _cards[index].isFrozen = !_cards[index].isFrozen;
      notifyListeners();
    }
  }

  void activateCard(String cardId) {
    final index = _cards.indexWhere((c) => c.id == cardId);
    if (index != -1) {
      _cards[index].isActivated = true;
      notifyListeners();
    }
  }

  void updateCardFundingCurrency(String cardId, String currency) {
    final index = _cards.indexWhere((c) => c.id == cardId);
    if (index == -1) return;
    _cards[index].fundingCurrency = currency.trim().toUpperCase();
    notifyListeners();
  }

  void updateCardControls({
    required String cardId,
    bool? atmEnabled,
    bool? posEnabled,
    bool? webEnabled,
    bool? internationalEnabled,
    double? dailyLimit,
    double? monthlyLimit,
    double? atmLimit,
    double? webLimit,
    double? posLimit,
  }) {
    final index = _cards.indexWhere((c) => c.id == cardId);
    if (index == -1) return;
    final card = _cards[index];
    if (atmEnabled != null) card.atmEnabled = atmEnabled;
    if (posEnabled != null) card.posEnabled = posEnabled;
    if (webEnabled != null) card.webEnabled = webEnabled;
    if (internationalEnabled != null) {
      card.internationalEnabled = internationalEnabled;
    }
    if (dailyLimit != null) card.dailyLimit = dailyLimit;
    if (monthlyLimit != null) card.monthlyLimit = monthlyLimit;
    if (atmLimit != null) card.atmLimit = atmLimit;
    if (webLimit != null) card.webLimit = webLimit;
    if (posLimit != null) card.posLimit = posLimit;
    notifyListeners();
  }

  // Beneficiaries
  final List<BeneficiaryItem> _beneficiaries = [
    const BeneficiaryItem(
      id: 'ben_1',
      name: 'Oluwaseun Adeyemi',
      accountNumber: '0123456789',
      bankCode: '058',
      bankName: 'Guaranty Trust Bank (GTBank)',
      phoneNumber: '08095550142',
    ),
    const BeneficiaryItem(
      id: 'ben_2',
      name: 'Chidi Obi',
      accountNumber: '2004914412',
      bankCode: '057',
      bankName: 'Zenith Bank PLC',
      phoneNumber: '08035550188',
    ),
    const BeneficiaryItem(
      id: 'ben_3',
      name: 'Tobi Adebayo',
      accountNumber: '2071849302',
      bankCode: '082',
      bankName: 'Tranzfa Bank (Same Bank)',
      phoneNumber: '08051234567',
      isIntraBank: true,
    ),
  ];

  List<BeneficiaryItem> get beneficiaries => List.unmodifiable(_beneficiaries);

  void addBeneficiary(BeneficiaryItem item) {
    final duplicate = _beneficiaries.any(
      (b) =>
          b.accountNumber == item.accountNumber && b.bankCode == item.bankCode,
    );
    if (!duplicate) {
      _beneficiaries.insert(0, item);
      notifyListeners();
    }
  }

  void removeBeneficiary(String id) {
    _beneficiaries.removeWhere((b) => b.id == id);
    notifyListeners();
  }

  // Standing Instructions
  final List<StandingInstructionItem> _standingInstructions = [];
  List<StandingInstructionItem> get standingInstructions =>
      List.unmodifiable(_standingInstructions);

  void addStandingInstruction(StandingInstructionItem item) {
    _standingInstructions.insert(0, item);
    notifyListeners();
  }

  void toggleStandingInstruction(String id) {
    final idx = _standingInstructions.indexWhere((s) => s.id == id);
    if (idx != -1) {
      _standingInstructions[idx] = _standingInstructions[idx].copyWith(
        isActive: !_standingInstructions[idx].isActive,
      );
      notifyListeners();
    }
  }

  void removeStandingInstruction(String id) {
    _standingInstructions.removeWhere((s) => s.id == id);
    notifyListeners();
  }

  // Cardless Withdrawal Paycodes
  final List<CardlessPaycodeItem> _cardlessPaycodes = [];

  // Tranzfa Savings & SafeLock Vaults
  final List<TranzfaSavingsPlan> _savingsPlans = [];
  List<TranzfaSavingsPlan> get savingsPlans => List.unmodifiable(_savingsPlans);

  double get totalSavingsBalance => _savingsPlans
      .where((p) => p.savedAmount > 0)
      .fold<double>(0.0, (sum, p) => sum + p.savedAmount);

  double get lockedSavingsBalance => _savingsPlans
      .where((p) => p.isLocked && p.savedAmount > 0)
      .fold<double>(0.0, (sum, p) => sum + p.savedAmount);

  double get targetSavingsBalance => _savingsPlans
      .where((p) => !p.isLocked && p.savedAmount > 0)
      .fold<double>(0.0, (sum, p) => sum + p.savedAmount);

  TranzfaSavingsPlan? createSavingsPlan({
    required String title,
    required SavingsPlanType type,
    required double targetAmount,
    required double initialDeposit,
    required DateTime maturityDate,
    required bool isLocked,
    double? earlyBreakPenaltyPercent,
  }) {
    final cleanTitle = SecurityService.sanitizeTextInput(title, maxLength: 60);
    if (cleanTitle.isEmpty || targetAmount <= 0 || initialDeposit < 0) {
      return null;
    }
    final ngn = ngnAccounts.first;
    if (initialDeposit > 0 && ngn.balance < initialDeposit) {
      return null;
    }

    final now = DateTime.now();
    final monthDelta = ((maturityDate.year - now.year) * 12) +
        (maturityDate.month - now.month);
    final months = monthDelta < 1 ? 1 : monthDelta;
    final penaltyPct = isLocked
        ? (earlyBreakPenaltyPercent ??
            TranzfaSavingsPlan.recommendedPenaltyPercentForMonths(months))
        : 0.0;

    if (initialDeposit > 0) {
      ngn.balance -= initialDeposit;
    }

    final plan = TranzfaSavingsPlan(
      id: 'sav_${now.microsecondsSinceEpoch}',
      title: cleanTitle,
      type: type,
      savedAmount: initialDeposit,
      targetAmount: targetAmount,
      targetMonths: months,
      createdAt: now,
      maturityDate: maturityDate,
      isLocked: isLocked,
      earlyBreakPenaltyPercent: penaltyPct,
      status: 'ACTIVE',
    );
    _savingsPlans.insert(0, plan);

    if (initialDeposit > 0) {
      _transactions.insert(
        0,
        TransactionItem(
          id: 'SAV-${now.millisecondsSinceEpoch.toString().substring(6)}',
          recipientName: isLocked
              ? 'SafeLock • ${plan.title}'
              : 'Target Savings • ${plan.title}',
          recipientTagOrIban: 'Maturity ${plan.formattedMaturityMonth}',
          amount: initialDeposit,
          currencyCode: 'NGN',
          currencySymbol: '₦',
          timestamp: now,
          isIncome: false,
          rail: RailType.ownAccount,
          status: TransactionStatus.completed,
          speedMetric: isLocked ? 'Locked Vault' : 'Savings Goal',
          category: 'Savings',
          accountId: ngn.id,
        ),
      );
    }

    notifyListeners();
    return plan;
  }

  bool topUpSavingsPlan(String planId, double amount) {
    if (amount <= 0 || !amount.isFinite) return false;
    final idx = _savingsPlans.indexWhere((p) => p.id == planId);
    if (idx < 0) return false;
    final plan = _savingsPlans[idx];
    final ngn = ngnAccounts.first;
    if (ngn.balance < amount) return false;

    final now = DateTime.now();
    ngn.balance -= amount;
    plan.savedAmount += amount;
    plan.status = 'ACTIVE';
    _transactions.insert(
      0,
      TransactionItem(
        id: 'SAV-${now.millisecondsSinceEpoch.toString().substring(6)}',
        recipientName: 'Savings Deposit • ${plan.title}',
        recipientTagOrIban: plan.isLocked
            ? 'SafeLock • ${plan.formattedMaturityMonth}'
            : 'Target • ${plan.formattedMaturityMonth}',
        amount: amount,
        currencyCode: 'NGN',
        currencySymbol: '₦',
        timestamp: now,
        isIncome: false,
        rail: RailType.ownAccount,
        status: TransactionStatus.completed,
        speedMetric: 'Instant',
        category: 'Savings',
        accountId: ngn.id,
      ),
    );
    notifyListeners();
    return true;
  }

  SavingsWithdrawalResult withdrawFromSavingsPlan({
    required String planId,
    required double amount,
    DateTime? now,
  }) {
    if (amount <= 0 || !amount.isFinite) {
      return const SavingsWithdrawalResult(
        success: false,
        grossAmount: 0,
        penaltyAmount: 0,
        penaltyPercent: 0,
        netCredited: 0,
        wasEarlyBreak: false,
        message: 'Enter a valid withdrawal amount.',
      );
    }
    final idx = _savingsPlans.indexWhere((p) => p.id == planId);
    if (idx < 0) {
      return const SavingsWithdrawalResult(
        success: false,
        grossAmount: 0,
        penaltyAmount: 0,
        penaltyPercent: 0,
        netCredited: 0,
        wasEarlyBreak: false,
        message: 'Savings plan not found.',
      );
    }
    final plan = _savingsPlans[idx];
    if (amount > plan.savedAmount) {
      return const SavingsWithdrawalResult(
        success: false,
        grossAmount: 0,
        penaltyAmount: 0,
        penaltyPercent: 0,
        netCredited: 0,
        wasEarlyBreak: false,
        message: 'Amount exceeds available plan balance.',
      );
    }

    final effectiveNow = now ?? DateTime.now();
    final earlyBreak = plan.isLocked && !plan.isMaturedAt(effectiveNow);
    final penaltyPercent = plan.effectivePenaltyPercentAt(effectiveNow);
    final penaltyAmount =
        double.parse((amount * (penaltyPercent / 100.0)).toStringAsFixed(2));
    final netCredited =
        double.parse((amount - penaltyAmount).toStringAsFixed(2));

    plan.savedAmount =
        double.parse((plan.savedAmount - amount).toStringAsFixed(2));
    if (plan.savedAmount <= 0.01) {
      plan.savedAmount = 0.0;
      plan.status = earlyBreak ? 'BROKEN' : 'COMPLETED';
    } else if (plan.isMaturedAt(effectiveNow)) {
      plan.status = 'MATURED';
    }

    final ngn = ngnAccounts.first;
    ngn.balance += netCredited;
    _transactions.insert(
      0,
      TransactionItem(
        id: 'SAV-${effectiveNow.millisecondsSinceEpoch.toString().substring(6)}',
        recipientName: earlyBreak
            ? 'Early Break • ${plan.title}'
            : 'Savings Payout • ${plan.title}',
        recipientTagOrIban: earlyBreak
            ? '${penaltyPercent.toStringAsFixed(0)}% Break Penalty (-₦${penaltyAmount.toStringAsFixed(2)})'
            : '0% Penalty • Matured',
        amount: netCredited,
        currencyCode: 'NGN',
        currencySymbol: '₦',
        timestamp: effectiveNow,
        isIncome: true,
        rail: RailType.ownAccount,
        status: TransactionStatus.completed,
        speedMetric: earlyBreak ? 'Early Break' : '0% Fee',
        category: 'Savings',
        accountId: ngn.id,
      ),
    );
    notifyListeners();

    return SavingsWithdrawalResult(
      success: true,
      grossAmount: amount,
      penaltyAmount: penaltyAmount,
      penaltyPercent: penaltyPercent,
      netCredited: netCredited,
      wasEarlyBreak: earlyBreak,
      message: earlyBreak
          ? 'SafeLock broken early. ${penaltyPercent.toStringAsFixed(0)}% fee (₦${penaltyAmount.toStringAsFixed(2)}) deducted; ₦${netCredited.toStringAsFixed(2)} credited.'
          : '₦${netCredited.toStringAsFixed(2)} moved to your Naira account with 0% fee.',
    );
  }
  List<CardlessPaycodeItem> get cardlessPaycodes =>
      List.unmodifiable(_cardlessPaycodes);

  CardlessPaycodeItem? generateCardlessPaycode({
    required double amount,
    required String channel,
    required String cashoutPin,
  }) {
    if (amount <= 0 || cashoutPin.length != 4) return null;
    if (!ApiService.hasLiveSession &&
        (!_isDemoSession || ngnAccounts.first.balance < amount)) {
      return null;
    }
    final rnd = Random.secure();
    final digits = List.generate(8, (_) => rnd.nextInt(10)).join();
    final item = CardlessPaycodeItem(
      id: 'pc_${DateTime.now().microsecondsSinceEpoch}',
      paycode: '${digits.substring(0, 4)}-${digits.substring(4)}',
      cashoutPin: cashoutPin,
      amount: amount,
      channel: channel,
      expiresAt: DateTime.now().add(const Duration(minutes: 30)),
    );
    if (_isDemoSession && !ApiService.hasLiveSession) {
      ngnAccounts.first.balance -= amount;
      _todaySpentNgn += amount;
    }
    _cardlessPaycodes.insert(0, item);
    _transactions.insert(
      0,
      TransactionItem(
        id: item.id,
        recipientName: 'Cardless Cash ($channel)',
        recipientTagOrIban: 'Paycode ${item.paycode}',
        amount: amount,
        currencyCode: 'NGN',
        currencySymbol: '₦',
        timestamp: DateTime.now(),
        isIncome: false,
        rail: RailType.ownAccount,
        status: TransactionStatus.completed,
        speedMetric: '30m validity',
        category: 'Cardless',
        accountId: ngnAccounts.first.id,
      ),
    );
    notifyListeners();
    return item;
  }

  // Soft Token (mToken OTP)
  String generateSoftTokenOtp() {
    return SecurityService.generateTotp6(_secretSalt);
  }

  // Support & Disputes
  final List<DisputeTicketItem> _disputeTickets = [];
  List<DisputeTicketItem> get disputeTickets =>
      List.unmodifiable(_disputeTickets);

  void submitDispute({
    required String reference,
    required String category,
    required String description,
    required double amount,
  }) {
    _disputeTickets.insert(
      0,
      DisputeTicketItem(
        id: 'DSP-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
        reference: reference,
        category: category,
        description: description,
        amount: amount,
        createdAt: DateTime.now(),
      ),
    );
    notifyListeners();
  }

  String submitSupportEmailTicket({
    required String subject,
    required String category,
    required String messageBody,
  }) {
    final ticketId =
        'SUP-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    _disputeTickets.insert(
      0,
      DisputeTicketItem(
        id: ticketId,
        reference: subject.trim(),
        category: category.trim().isEmpty ? 'Support Email' : category.trim(),
        description: messageBody.trim(),
        amount: 0,
        status: 'SENT TO SUPPORT@TRANZFA.NG',
        createdAt: DateTime.now(),
      ),
    );
    notifyListeners();
    return ticketId;
  }

  Future<Map<String, dynamic>> submitDisputeAsync({
    required String reference,
    required String category,
    required String description,
    required double amount,
  }) async {
    if (ApiService.hasLiveSession) {
      final res = await ApiService.createDisputeTicket(
        reference: reference,
        category: category,
        description: description,
        amount: amount,
      );
      if (res['success'] == true && res['ticket'] is Map<String, dynamic>) {
        final t = res['ticket'] as Map<String, dynamic>;
        final ticketId = t['ticketNumber']?.toString() ?? 'DSP-LIVE';
        _disputeTickets.insert(
          0,
          DisputeTicketItem(
            id: ticketId,
            reference: reference,
            category: category,
            description: description,
            amount: amount,
            status: t['status']?.toString() ?? 'OPEN',
            createdAt: DateTime.now(),
          ),
        );
        notifyListeners();
        return {'success': true, 'ticketId': ticketId};
      }
      return {
        'success': false,
        'message': res['message']?.toString() ?? 'Unable to submit dispute.',
      };
    }

    submitDispute(
      reference: reference,
      category: category,
      description: description,
      amount: amount,
    );
    return {'success': true, 'ticketId': _disputeTickets.first.id};
  }

  Future<String?> submitSupportEmailTicketAsync({
    required String subject,
    required String category,
    required String messageBody,
  }) async {
    if (ApiService.hasLiveSession) {
      final res = await ApiService.submitSupportTicket(
        category: category,
        subject: subject,
        messageBody: messageBody,
      );
      if (res['success'] == true && res['ticket'] is Map<String, dynamic>) {
        final t = res['ticket'] as Map<String, dynamic>;
        final ticketId = t['ticketNumber']?.toString() ?? 'SUP-LIVE';
        _disputeTickets.insert(
          0,
          DisputeTicketItem(
            id: ticketId,
            reference: subject.trim(),
            category: category.trim().isEmpty ? 'Support Email' : category.trim(),
            description: messageBody.trim(),
            amount: 0,
            status: t['deliveryStatus']?.toString() ?? 'QUEUED_IN_DESK',
            createdAt: DateTime.now(),
          ),
        );
        notifyListeners();
        return ticketId;
      }
      return null;
    }
    return submitSupportEmailTicket(
      subject: subject,
      category: category,
      messageBody: messageBody,
    );
  }

  Future<void> refreshSupportHistory() async {
    if (!ApiService.hasLiveSession) return;
    final disputes = await ApiService.listDisputeTickets();
    final tickets = await ApiService.listSupportTickets();
    final combined = <DisputeTicketItem>[];
    for (final raw in disputes) {
      combined.add(DisputeTicketItem(
        id: raw['ticketNumber']?.toString() ?? raw['id']?.toString() ?? 'DSP',
        reference: raw['reference']?.toString() ?? '',
        category: raw['category']?.toString() ?? 'Dispute',
        description: raw['description']?.toString() ?? '',
        amount: (raw['amount'] as num?)?.toDouble() ?? 0.0,
        status: raw['status']?.toString() ?? 'OPEN',
        createdAt: DateTime.tryParse(raw['createdAt']?.toString() ?? '') ??
            DateTime.now(),
      ));
    }
    for (final raw in tickets) {
      combined.add(DisputeTicketItem(
        id: raw['ticketNumber']?.toString() ?? raw['id']?.toString() ?? 'SUP',
        reference: raw['subject']?.toString() ?? raw['reference']?.toString() ?? '',
        category: raw['category']?.toString() ?? 'Support Email',
        description: raw['description']?.toString() ?? '',
        amount: 0.0,
        status: raw['deliveryStatus']?.toString() ?? raw['status']?.toString() ?? 'OPEN',
        createdAt: DateTime.tryParse(raw['createdAt']?.toString() ?? '') ??
            DateTime.now(),
      ));
    }
    if (combined.isNotEmpty) {
      combined.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _disputeTickets
        ..clear()
        ..addAll(combined);
      notifyListeners();
    }
  }

  void recordCollectionPayment({
    required String reference,
    required String billerName,
    required String groupName,
    required String payerReference,
    required double amount,
    double fee = 100.0,
  }) {
    if (activeAccount.balance >= amount + fee) {
      activeAccount.balance -= (amount + fee);
    }
    _transactions.insert(
      0,
      TransactionItem(
        id: reference,
        recipientName: billerName,
        recipientTagOrIban: '$groupName • $payerReference',
        amount: amount,
        currencyCode: activeAccount.code,
        currencySymbol: activeAccount.symbol,
        timestamp: DateTime.now(),
        isIncome: false,
        rail: RailType.interbankNip,
        status: TransactionStatus.completed,
        speedMetric: 'Instant Collection',
        category: groupName,
        accountId: activeAccount.id,
      ),
    );
    notifyListeners();
  }

  // Transactions & Bills
  final List<TransactionItem> _transactions = [];
  List<TransactionItem> get transactions => List.unmodifiable(_transactions);

  final List<ScheduledBillItem> _scheduledBills = [];
  final List<BillHistoryItem> _billHistory = [];

  List<ScheduledBillItem> get scheduledBills =>
      List.unmodifiable(_scheduledBills);
  List<BillHistoryItem> get billHistory => List.unmodifiable(_billHistory);

  void setScheduledBills(List<ScheduledBillItem> items) {
    _scheduledBills
      ..clear()
      ..addAll(items);
    notifyListeners();
  }

  void setBillHistory(List<BillHistoryItem> items) {
    _billHistory
      ..clear()
      ..addAll(items);
    notifyListeners();
  }

  void recordBillPayment({
    required String id,
    required String title,
    required String subtitle,
    required double amount,
    required String category,
    String currencySymbol = '₦',
  }) {
    if (!amount.isFinite || amount <= 0) return;
    _billHistory.insert(
      0,
      BillHistoryItem(
        id: id,
        title: title,
        subtitle: subtitle,
        amount: amount,
        currencySymbol: currencySymbol,
        category: category,
        timestamp: DateTime.now(),
      ),
    );
    _transactions.insert(
      0,
      TransactionItem(
        id: id,
        recipientName: title,
        recipientTagOrIban: subtitle,
        amount: amount,
        currencyCode: 'NGN',
        currencySymbol: currencySymbol,
        timestamp: DateTime.now(),
        isIncome: false,
        rail: RailType.ownAccount,
        status: TransactionStatus.completed,
        speedMetric: 'Instant',
        category: category,
        accountId: ngnAccounts.first.id,
      ),
    );
    if (amount > 0 && ngnAccounts.first.balance >= amount) {
      ngnAccounts.first.balance -= amount;
      _todaySpentNgn += amount;
    }
    if (!_isDemoSession && ApiService.hasLiveSession) {
      unawaited(Future.wait([
        refreshProfileFromServer(),
        refreshTransactions(),
      ]));
    }
    notifyListeners();
  }

  // Session Lifecycle
  void login(String name, String email) {
    _isLoggedIn = true;
    _requiresReauth = false;
    _requiresResumeUnlock = false;
    _isDemoSession = email.toLowerCase().contains('demo@') ||
        ApiService.authBaseUrl.trim().isEmpty;
    _hasProvisionedBankAccount = _isDemoSession;
    _userFullName = name;
    _userFirstName = name.split(' ').first;
    _userEmail = email;
    _userTag = _userFullName.isEmpty
        ? ''
        : '@${name.toLowerCase().replaceAll(' ', '')}';
    _seedDefaultDemoDataIfNeeded();
    notifyListeners();
  }

  void _setAccountBalanceByCode(
    String code,
    double balance, {
    bool onlyIfZero = false,
  }) {
    final idx = _accounts.indexWhere((a) => a.code == code);
    if (idx < 0) return;
    if (onlyIfZero && _accounts[idx].balance != 0.0) return;
    _accounts[idx].balance = balance;
  }

  void applyServerProfile(Map<String, dynamic> profile) {
    final firstName = profile['firstName']?.toString() ?? '';
    final lastName = profile['lastName']?.toString() ?? '';
    final fullName = profile['fullName']?.toString().trim();
    _userFirstName = firstName;
    _userFullName = fullName?.isNotEmpty == true
        ? fullName!
        : [firstName, lastName].where((part) => part.isNotEmpty).join(' ');
    _userEmail = profile['email']?.toString() ?? _userEmail;
    _userPhone = profile['phone']?.toString() ?? '';
    _userTag = _userFullName.isEmpty
        ? ''
        : '@${_userFullName.toLowerCase().replaceAll(' ', '')}';
    _isDemoSession = profile['customerId']?.toString() == 'demo001' ||
        (_userEmail.toLowerCase() == 'demo@tranzfa.test');
    final rawPinSet = profile.containsKey('isPinSet')
        ? profile['isPinSet']
        : profile['pinSet'];
    if (rawPinSet != null) {
      _isPinSet = rawPinSet == true;
      SecureVaultService.setPinSet(_isPinSet);
    }
    if (!_isDemoSession) {
      _hasRegisteredAccount = true;
      _transactions.removeWhere((tx) => tx.id.startsWith('TRX-901'));
    }

    final tier = profile['kycTier']?.toString().toUpperCase();
    _currentKycTier = switch (tier) {
      'TIER_2' => KycTierLevel.tier2,
      'TIER_3' => KycTierLevel.tier3,
      _ => KycTierLevel.tier1,
    };
    _dailyTransferLimit = activeKycTierInfo.dailyLimit;
    _singleTransactionLimit = activeKycTierInfo.singleLimit;

    final primaryBalance =
        (profile['primaryAccountBalance'] as num?)?.toDouble() ?? 0.0;
    final rawAcctNo = profile['primaryAccountNumber']?.toString().trim() ?? '';
    _hasProvisionedBankAccount = rawAcctNo.isNotEmpty;
    final primaryAcctNo = rawAcctNo.isNotEmpty
        ? rawAcctNo
        : (_isDemoSession ? '2048591823' : '');
    final primaryBankCode = profile['primaryBankCode']?.toString() ?? '090999';

    _accounts[0] = CurrencyAccount(
      id: 'accNgnSavings',
      code: 'NGN',
      name: 'Savings Account',
      symbol: '₦',
      flag: '🇳🇬',
      balance: primaryBalance,
      type: AccountType.savings,
      accountNumber: primaryAcctNo,
      routingOrIban: primaryAcctNo.isNotEmpty
          ? 'Code $primaryBankCode • Tier ${_currentKycTier.index + 1}'
          : 'Profile verified • Bank account pending Oreban CBS activation',
    );

    if (_isDemoSession) {
      _setAccountBalanceByCode('USD', 840.0, onlyIfZero: true);
      _setAccountBalanceByCode('EUR', 410.0, onlyIfZero: true);
      _setAccountBalanceByCode('GBP', 260.0, onlyIfZero: true);
      _setAccountBalanceByCode('USDC', 1250.0, onlyIfZero: true);
      _setAccountBalanceByCode('USDT', 500.0, onlyIfZero: true);
      if (_globalBankDetails.usdAccountNumber.isEmpty) {
        _globalBankDetails = GlobalBankDetails(
          usdAccountNumber: '8392019485',
          usdRoutingNumber: '026073150',
          usdBankName: 'Community Federal Savings Bank (USA)',
          usdSwiftCode: 'CMFGUS33',
          eurIban: 'DE89370400440532013000',
          eurBicSwift: 'COBADEFFXXX',
          eurBankName: 'Tranzfa Europe SEPA Partner',
          gbpAccountNumber: '40291827',
          gbpSortCode: '04-00-75',
          gbpBankName: 'Tranzfa UK Faster Payments',
          beneficiaryName: _userFullName.isEmpty ? 'Demo User' : _userFullName,
        );
      }
    }

    _seedDefaultDemoDataIfNeeded();
    notifyListeners();
  }

  void _seedDefaultDemoDataIfNeeded() {
    if (_isDemoSession && _accounts.first.balance == 0.0) {
      _accounts[0] = CurrencyAccount(
        id: 'accNgnSavings',
        code: 'NGN',
        name: 'Savings Account',
        symbol: '₦',
        flag: '🇳🇬',
        balance: 10000000.0,
        type: AccountType.savings,
        accountNumber: '2048591823',
        routingOrIban: 'Code 090286 • Tier ${_currentKycTier.index + 1}',
      );
      _setAccountBalanceByCode('USD', 840.0);
      _setAccountBalanceByCode('EUR', 410.0);
      _setAccountBalanceByCode('GBP', 260.0);
      _setAccountBalanceByCode('USDC', 1250.0);
      _setAccountBalanceByCode('USDT', 500.0);
      if (_globalCashbackUsd == 0.0) {
        _globalCashbackUsd = 14.50;
        _globalRewardPoints = 1450;
      }
      if (_globalBankDetails.usdAccountNumber.isEmpty) {
        _globalBankDetails = GlobalBankDetails(
          usdAccountNumber: '8392019485',
          usdRoutingNumber: '026073150',
          usdBankName: 'Community Federal Savings Bank (USA)',
          usdSwiftCode: 'CMFGUS33',
          eurIban: 'DE89370400440532013000',
          eurBicSwift: 'COBADEFFXXX',
          eurBankName: 'Tranzfa Europe SEPA Partner',
          gbpAccountNumber: '40291827',
          gbpSortCode: '04-00-75',
          gbpBankName: 'Tranzfa UK Faster Payments',
          beneficiaryName: _userFullName.isEmpty ? 'Demo User' : _userFullName,
        );
      }
    }
    if (_cards.isEmpty && _isLoggedIn) {
      final holder =
          _userFullName.trim().isNotEmpty ? _userFullName.trim() : 'DEMO USER';
      _cards.addAll([
        TranzfaCard(
          id: 'cardVerve1',
          cardHolderName: holder,
          cardNumber: '5061 0519 8842 4821',
          expiryDate: '09/28',
          cvv: '418',
          cardType: 'VERVE DEBIT',
          brand: 'VERVE',
          isVirtual: false,
          isGoldTier: false,
          monthlyLimit: 2000000,
          dailyLimit: 500000,
          atmLimit: 150000,
          webLimit: 300000,
          currentSpent: 84500,
        ),
        TranzfaCard(
          id: 'cardMcVirtual',
          cardHolderName: holder,
          cardNumber: '5399 8314 7021 8094',
          expiryDate: '12/29',
          cvv: '729',
          cardType: 'GOLD ASSET',
          brand: 'MASTERCARD',
          isVirtual: false,
          isGoldTier: true,
          monthlyLimit: 3500000,
          dailyLimit: 1000000,
          atmLimit: 250000,
          webLimit: 800000,
          internationalEnabled: true,
          currentSpent: 142000,
        ),
        TranzfaCard(
          id: 'cardVisaIntl',
          cardHolderName: holder,
          cardNumber: '4532 7108 6639 9142',
          expiryDate: '07/30',
          cvv: '604',
          cardType: 'VIRTUAL GLOBAL',
          brand: 'VISA',
          fundingCurrency: 'USDC',
          isVirtual: true,
          isGoldTier: false,
          monthlyLimit: 2500,
          dailyLimit: 1000,
          atmLimit: 0,
          atmEnabled: false,
          webLimit: 750,
          internationalEnabled: true,
          currentSpent: 120,
          cashbackBalanceUsd: 14.50,
          rewardPoints: 1450,
        ),
      ]);
    }
    if (_transactions.isEmpty && _isDemoSession) {
      _transactions.addAll([
        TransactionItem(
          id: 'TRX-90124',
          recipientName: 'Chidi Okonkwo',
          recipientTagOrIban: 'Access Bank • Instant Credit',
          amount: 145000.0,
          currencyCode: 'NGN',
          currencySymbol: '₦',
          timestamp: DateTime.now().subtract(const Duration(hours: 2)),
          isIncome: true,
          rail: RailType.interbankNip,
          status: TransactionStatus.completed,
          speedMetric: 'Instant',
          category: 'Credit',
          accountId: 'accNgnSavings',
        ),
        TransactionItem(
          id: 'TRX-90123',
          recipientName: 'Oluwaseun Adeyemi',
          recipientTagOrIban: 'GTBank • 0123456789',
          amount: 25000.0,
          currencyCode: 'NGN',
          currencySymbol: '₦',
          timestamp: DateTime.now().subtract(const Duration(hours: 6)),
          isIncome: false,
          rail: RailType.interbankNip,
          status: TransactionStatus.completed,
          speedMetric: 'Instant',
          category: 'Transfer',
        ),
        TransactionItem(
          id: 'TRX-90119',
          recipientName: 'Ikeja Electric Prepaid',
          recipientTagOrIban: 'Meter 45019283741',
          amount: 12000.0,
          currencyCode: 'NGN',
          currencySymbol: '₦',
          timestamp: DateTime.now().subtract(const Duration(days: 1)),
          isIncome: false,
          rail: RailType.ownAccount,
          status: TransactionStatus.completed,
          speedMetric: 'Token Sent',
          category: 'Electricity',
        ),
      ]);
    }
    if (_savingsPlans.isEmpty && _isDemoSession) {
      final now = DateTime.now();
      _savingsPlans.addAll([
        TranzfaSavingsPlan(
          id: 'savDemoSafeLock',
          title: 'House Rent SafeLock',
          type: SavingsPlanType.safeLock,
          savedAmount: 120000.0,
          targetAmount: 300000.0,
          targetMonths: 6,
          createdAt: now.subtract(const Duration(days: 14)),
          maturityDate: DateTime(now.year, now.month + 6, now.day),
          isLocked: true,
          earlyBreakPenaltyPercent: 10.0,
          status: 'ACTIVE',
        ),
        TranzfaSavingsPlan(
          id: 'savDemoTarget',
          title: 'Emergency Target',
          type: SavingsPlanType.target,
          savedAmount: 45000.0,
          targetAmount: 150000.0,
          targetMonths: 3,
          createdAt: now.subtract(const Duration(days: 5)),
          maturityDate: DateTime(now.year, now.month + 3, now.day),
          isLocked: false,
          earlyBreakPenaltyPercent: 0.0,
          status: 'ACTIVE',
        ),
      ]);
    }
  }

  void logout() {
    _isLoggedIn = false;
    _requiresReauth = false;
    _requiresResumeUnlock = false;
    _suppressLifecycleLock = false;
    _isDemoSession = false;
    _hasProvisionedBankAccount = false;
    _pinPromptShownThisSession = false;
    _userFullName = '';
    _userFirstName = '';
    _userTag = '';
    _userEmail = '';
    _userAvatar = '';
    _userAvatarBytes = null;
    _userPhone = '';
    _userAddress = '';
    _userDob = '';
    _userGender = '';
    _userBvn = '';
    _userNin = '';
    _nextOfKinName = '';
    _nextOfKinRelationship = '';
    _nextOfKinPhone = '';
    _todaySpentNgn = 0.0;
    _globalBankDetails = const GlobalBankDetails(
      usdAccountNumber: '',
      usdRoutingNumber: '',
      usdBankName: 'Not provisioned',
      usdSwiftCode: '',
      eurIban: '',
      eurBicSwift: '',
      eurBankName: 'Not provisioned',
      gbpAccountNumber: '',
      gbpSortCode: '',
      gbpBankName: 'Not provisioned',
      beneficiaryName: '',
    );
    _accounts = _defaultEmptyAccounts();
    _selectedAccountId = 'accNgnSavings';
    _selectedCurrencyCode = 'NGN';
    _cards.clear();
    _transactions.clear();
    _scheduledBills.clear();
    _billHistory.clear();
    _cardlessPaycodes.clear();
    _disputeTickets.clear();
    _invoices.clear();
    _savingsPlans.clear();
    notifyListeners();
  }

  // Transfers
  Future<TransferExecutionResult> executeNipInterbankTransfer({
    required String accountNumber,
    required String bankCode,
    required String bankName,
    required String recipientName,
    required double amount,
    String? narration,
    String? transactionPin,
  }) async {
    return CoreBankingService.executeInterbankTransfer(
      accountNumber: accountNumber,
      bankCode: bankCode,
      bankName: bankName,
      recipientName: recipientName,
      amount: amount,
      narration: narration,
      transactionPin: transactionPin,
    );
  }

  Future<TransferExecutionResult> executeTranzfaTransfer({
    required RailType rail,
    required String accountNumber,
    required String bankCode,
    required String bankName,
    required String recipientName,
    required double amount,
    String? sourceAccountId,
    String? destinationAccountId,
    String? narration,
    String? transactionPin,
  }) async {
    if (amount <= 0 || !amount.isFinite) {
      return TransferExecutionResult(
        success: false,
        reference: '',
        sessionId: '',
        amount: amount,
        fee: 0,
        recipientName: recipientName,
        bankName: bankName,
        accountNumber: accountNumber,
        status: 'FAILED',
        message: 'Enter a valid transfer amount.',
        timestamp: DateTime.now(),
      );
    }

    if (!_isDemoSession && rail != RailType.ownAccount) {
      final res = await executeNipInterbankTransfer(
        accountNumber: accountNumber,
        bankCode: bankCode,
        bankName: bankName,
        recipientName: recipientName,
        amount: amount,
        narration: narration,
        transactionPin: transactionPin,
      );
      final normalized = res.status.toUpperCase();
      final accepted = res.success ||
          const {
            'PENDING',
            'PROCESSING',
            'ACCEPTED',
            'HELD_FOR_REVIEW',
          }.contains(normalized);
      if (accepted) {
        final ngn = ngnAccounts.first;
        if (ngn.balance >= amount + res.fee) {
          ngn.balance -= (amount + res.fee);
          _todaySpentNgn += amount;
        }
        _prependTransaction(
          id: res.reference.isNotEmpty
              ? res.reference
              : SecurityService.generateIdempotencyKey('TRZ').toUpperCase(),
          title: recipientName,
          subtitle: '$bankName • $accountNumber',
          amount: amount,
          currencyCode: 'NGN',
          isIncome: false,
          rail: rail,
          status: const {'PENDING', 'PROCESSING', 'HELD_FOR_REVIEW'}
                  .contains(normalized)
              ? TransactionStatus.pending
              : TransactionStatus.completed,
          speedMetric: 'Instant',
          category: 'Transfer',
          accountId: ngn.id,
        );
        unawaited(Future.wait([
          refreshProfileFromServer(),
          refreshTransactions(),
        ]));
        notifyListeners();
      }
      return res;
    }

    final src = _accounts.firstWhere(
      (a) => a.id == (sourceAccountId ?? _selectedAccountId),
      orElse: () => ngnAccounts.first,
    );

    final double fee = switch (rail) {
      RailType.ownAccount => 0.0,
      RailType.intraBank => 0.0,
      RailType.phoneTransfer => 0.0,
      RailType.interbankNip =>
        amount <= 5000 ? 10.75 : (amount <= 50000 ? 26.88 : 53.75),
      RailType.bulkTransfer => 26.88,
      RailType.international || RailType.swift || RailType.sepa => 2.5,
    };

    if (rail != RailType.ownAccount && src.code == 'NGN') {
      if (amount > _singleTransactionLimit) {
        return TransferExecutionResult(
          success: false,
          reference: '',
          sessionId: '',
          amount: amount,
          fee: fee,
          recipientName: recipientName,
          bankName: bankName,
          accountNumber: accountNumber,
          status: 'FAILED',
          message: 'Amount exceeds your single transaction limit.',
          timestamp: DateTime.now(),
        );
      }
      if (_todaySpentNgn + amount > _dailyTransferLimit) {
        return TransferExecutionResult(
          success: false,
          reference: '',
          sessionId: '',
          amount: amount,
          fee: fee,
          recipientName: recipientName,
          bankName: bankName,
          accountNumber: accountNumber,
          status: 'FAILED',
          message: 'Transfer exceeds your remaining daily limit.',
          timestamp: DateTime.now(),
        );
      }
    }

    if (src.balance < amount + fee) {
      return TransferExecutionResult(
        success: false,
        reference: '',
        sessionId: '',
        amount: amount,
        fee: fee,
        recipientName: recipientName,
        bankName: bankName,
        accountNumber: accountNumber,
        status: 'FAILED',
        message: 'Insufficient balance in ${src.name}.',
        timestamp: DateTime.now(),
      );
    }

    src.balance -= (amount + fee);
    if (rail == RailType.ownAccount && destinationAccountId != null) {
      final dstIdx = _accounts.indexWhere((a) => a.id == destinationAccountId);
      if (dstIdx >= 0) {
        _accounts[dstIdx].balance += amount;
      }
    } else if (src.code == 'NGN') {
      _todaySpentNgn += amount;
    }

    final safeRecipient = SecurityService.sanitizeTextInput(recipientName, maxLength: 80);
    final ref = SecurityService.generateIdempotencyKey('TRZ').toUpperCase();
    _transactions.insert(
      0,
      TransactionItem(
        id: ref,
        recipientName: safeRecipient,
        recipientTagOrIban: '$bankName • $accountNumber',
        amount: amount,
        currencyCode: src.code,
        currencySymbol: src.symbol,
        timestamp: DateTime.now(),
        isIncome: false,
        rail: rail,
        status: TransactionStatus.completed,
        speedMetric: 'Instant',
        category: rail == RailType.ownAccount ? 'Own Account' : 'Transfer',
        accountId: src.id,
      ),
    );
    notifyListeners();

    return TransferExecutionResult(
      success: true,
      reference: ref,
      sessionId: 'SESS-$ref',
      amount: amount,
      fee: fee,
      recipientName: safeRecipient,
      bankName: bankName,
      accountNumber: accountNumber,
      status: 'SUCCESSFUL',
      message: 'Transfer successful.',
      timestamp: DateTime.now(),
    );
  }

  Future<bool> executeVtuPayment({
    required String title,
    required String subtitle,
    required double amount,
    required String currencyCode,
    required String category,
  }) async {
    if (!amount.isFinite || amount <= 0) return false;
    final ref = 'VTU-${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}';
    recordBillPayment(
      id: ref,
      title: title,
      subtitle: subtitle,
      amount: amount,
      category: category,
      currencySymbol: _symbolForCurrency(currencyCode),
    );
    return true;
  }
}
