import 'dart:async';
import 'package:flutter/material.dart';
import '../models/banking_models.dart';
import 'core_banking_service.dart';
import 'api_service.dart';

enum AppThemePreference { system, dark, light }

class BankingService extends ChangeNotifier {
  // Theme Preference State
  AppThemePreference _themePreference = AppThemePreference.system;

  AppThemePreference get themePreference => _themePreference;

  ThemeMode get themeMode {
    switch (_themePreference) {
      case AppThemePreference.dark:
        return ThemeMode.dark;
      case AppThemePreference.light:
        return ThemeMode.light;
      case AppThemePreference.system:
      default:
        return ThemeMode.system;
    }
  }

  void setThemePreference(AppThemePreference pref) {
    _themePreference = pref;
    notifyListeners();
  }

  // User Session State
  bool _isLoggedIn = false;
  String _userFullName = "Sarah Okonjo";
  String _userFirstName = "Sarah";
  String _userTag = "@sarahokonjo";
  String _userEmail = "sarah.okonjo@tranzfa.io";
  String _userAvatar = "https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=150";

  // Personal Profile Details State
  String _userPhone = "+234 812 345 6789";
  String _userAddress = "14 Admiralty Way, Lekki Phase 1, Lagos";
  String _userDob = "14 Oct, 1994";
  String _userGender = "Female";
  String _userBvn = "22291048102";
  String _userNin = "71092837491";
  String _nextOfKinName = "David Okonjo";
  String _nextOfKinRelationship = "Brother";
  String _nextOfKinPhone = "+234 803 987 6543";

  // KYC Tier & Limits State
  KycTierLevel _currentKycTier = KycTierLevel.tier2;
  double _todaySpentNgn = 350000.00;

  bool get isLoggedIn => _isLoggedIn;
  String get userFullName => _userFullName;
  String get userFirstName => _userFirstName;
  String get userTag => _userTag;
  String get userEmail => _userEmail;
  String get userAvatar => _userAvatar;

  String get userPhone => _userPhone;
  String get userAddress => _userAddress;
  String get userDob => _userDob;
  String get userGender => _userGender;
  String get userBvn => _userBvn;
  String get userNin => _userNin;
  String get nextOfKinName => _nextOfKinName;
  String get nextOfKinRelationship => _nextOfKinRelationship;
  String get nextOfKinPhone => _nextOfKinPhone;

  void updatePersonalDetails({
    required String fullName,
    required String email,
    required String phone,
    required String address,
    required String nextOfKinName,
    required String nextOfKinRelationship,
    required String nextOfKinPhone,
  }) {
    _userFullName = fullName;
    _userFirstName = fullName.split(' ').first;
    _userEmail = email;
    _userPhone = phone;
    _userAddress = address;
    _nextOfKinName = nextOfKinName;
    _nextOfKinRelationship = nextOfKinRelationship;
    _nextOfKinPhone = nextOfKinPhone;
    notifyListeners();
  }


  KycTierLevel get currentKycTier => _currentKycTier;
  double get todaySpentNgn => _todaySpentNgn;

  KycTierInfo get activeKycTierInfo {
    return getKycTierInfo(_currentKycTier);
  }

  KycTierInfo getKycTierInfo(KycTierLevel level) {
    switch (level) {
      case KycTierLevel.tier1:
        return KycTierInfo(
          level: KycTierLevel.tier1,
          title: 'Tier 1 • Basic',
          badgeText: 'TIER 1',
          description: 'Basic identity setup for instant daily transfers.',
          dailyLimit: 300000.00,
          singleLimit: 50000.00,
          maxBalance: 300000.00,
          requirements: ['Full Legal Name & DOB', 'Phone Number Verification', 'Bank Verification Number (BVN)'],
          perks: ['NGN NUBAN Account', 'Instant Local Bank Transfers', 'Airtime & Utility Bills Payment'],
          status: _currentKycTier == KycTierLevel.tier1
              ? KycVerificationStatus.verified
              : KycVerificationStatus.verified,
        );
      case KycTierLevel.tier2:
        return KycTierInfo(
          level: KycTierLevel.tier2,
          title: 'Tier 2 • Verified Standard',
          badgeText: 'TIER 2 VERIFIED',
          description: 'Higher transfer limits and access to multi-currency virtual accounts.',
          dailyLimit: 5000000.00,
          singleLimit: 1000000.00,
          maxBalance: 10000000.00,
          requirements: ['NIN Verification', 'Valid Government ID (Passport / Driver License)', 'Facial Selfie Verification'],
          perks: ['₦5,000,000 Daily Limit', 'Global USD & EUR Virtual Accounts', 'Virtual Debit Card Creation', 'Yield Vault Access (8.5% APY)'],
          status: _currentKycTier.index >= KycTierLevel.tier2.index
              ? KycVerificationStatus.verified
              : KycVerificationStatus.unverified,
        );
      case KycTierLevel.tier3:
        return KycTierInfo(
          level: KycTierLevel.tier3,
          title: 'Tier 3 • Ultra Premium',
          badgeText: 'TIER 3 UNLIMITED',
          description: 'Unlimited transaction caps, physical metal card, & priority VIP support.',
          dailyLimit: 50000000.00, // 50M NGN (~Unlimited)
          singleLimit: 10000000.00,
          maxBalance: -1, // Unlimited
          requirements: ['Proof of Address (Utility Bill / Bank Statement)', 'Biometric Liveness Scan', 'Source of Wealth Declaration'],
          perks: ['Unlimited Daily Transfers', 'Physical Obsidian Gold Metal Card', 'Unlimited Crypto Swaps', 'Dedicated Account Manager'],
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

  void upgradeKycTier(KycTierLevel newTier) {
    _currentKycTier = newTier;
    notifyListeners();
  }


  // Selected Active Currency for Balance Toggle
  String _selectedCurrencyCode = "NGN";
  String get selectedCurrencyCode => _selectedCurrencyCode;

  // Live Multi-Currency Accounts
  final List<CurrencyAccount> _accounts = [
    CurrencyAccount(
      id: 'acc_ngn',
      code: 'NGN',
      name: 'Nigerian Naira',
      symbol: '₦',
      flag: '🇳🇬',
      balance: 1240500.00,
      type: AccountType.fiat,
      accountNumber: '0123 4567 89',
      routingOrIban: '044000012',
    ),
    CurrencyAccount(
      id: 'acc_usd',
      code: 'USD',
      name: 'United States Dollar',
      symbol: '\$',
      flag: '🇺🇸',
      balance: 48920.50,
      type: AccountType.fiat,
      accountNumber: '9876 5432 10',
      routingOrIban: '021000021',
    ),
    CurrencyAccount(
      id: 'acc_eur',
      code: 'EUR',
      name: 'Euro Vault',
      symbol: '€',
      flag: '🇪🇺',
      balance: 12450.00,
      type: AccountType.fiat,
      accountNumber: 'DE89 3704 0044 0532 0130 00',
      routingOrIban: 'DBKDEFDF',
    ),
    CurrencyAccount(
      id: 'acc_gbp',
      code: 'GBP',
      name: 'British Pound',
      symbol: '£',
      flag: '🇬🇧',
      balance: 8350.25,
      type: AccountType.fiat,
      accountNumber: 'UK64 1234 5678 9012 34',
      routingOrIban: 'BARC2234',
    ),
    CurrencyAccount(
      id: 'acc_usdc',
      code: 'USDC',
      name: 'USD Coin Stablecoin',
      symbol: '\$',
      flag: '💵',
      balance: 15420.80,
      type: AccountType.crypto,
      accountNumber: '0x71C...39A2',
      routingOrIban: '0x71C...39A2',
    ),
    CurrencyAccount(
      id: 'acc_usdt',
      code: 'USDT',
      name: 'Tether USD Stablecoin',
      symbol: '\$',
      flag: '₮',
      balance: 8240.50,
      type: AccountType.crypto,
      accountNumber: '0x71C...39A2',
      routingOrIban: '0x71C...39A2',
    ),
    CurrencyAccount(
      id: 'acc_usde',
      code: 'USDe',
      name: 'Ethena USDe Synthetic USD',
      symbol: '\$',
      flag: '🔹',
      balance: 4500.00,
      type: AccountType.crypto,
      accountNumber: '0x71C...39A2',
      routingOrIban: '0x71C...39A2',
    ),
    CurrencyAccount(
      id: 'acc_btc',
      code: 'BTC',
      name: 'Bitcoin Vault',
      symbol: '₿',
      flag: '₿',
      balance: 0.45,
      type: AccountType.crypto,
      accountNumber: 'bc1q...982x',
      routingOrIban: 'bc1q...982x',
    ),
    CurrencyAccount(
      id: 'acc_eth',
      code: 'ETH',
      name: 'Ethereum Vault',
      symbol: 'Ξ',
      flag: 'Ξ',
      balance: 3.82,
      type: AccountType.crypto,
      accountNumber: '0x71C...39A2',
      routingOrIban: '0x71C...39A2',
    ),
    CurrencyAccount(
      id: 'acc_sol',
      code: 'SOL',
      name: 'Solana Wallet',
      symbol: '◎',
      flag: '◎',
      balance: 42.50,
      type: AccountType.crypto,
      accountNumber: '9x8K...22pL',
      routingOrIban: '9x8K...22pL',
    ),
  ];

  List<CurrencyAccount> get accounts => _accounts;

  final GlobalBankDetails _globalBankDetails = GlobalBankDetails(
    usdAccountNumber: '49201938102',
    usdRoutingNumber: '021000021',
    usdBankName: 'Choice Bank & Trust (USA)',
    usdSwiftCode: 'CHUSUS33',
    eurIban: 'DE89 3704 0044 0532 0130 00',
    eurBicSwift: 'DBKDEFDF',
    eurBankName: 'Deutsche Handelsbank (Germany)',
    beneficiaryName: 'Sarah Okonjo / Tranzfa Global',
  );

  GlobalBankDetails get globalBankDetails => _globalBankDetails;

  CurrencyAccount get activeAccount {
    return _accounts.firstWhere(
      (acc) => acc.code == _selectedCurrencyCode,
      orElse: () => _accounts.first,
    );
  }

  // Virtual Cards
  final List<TranzfaCard> _cards = [
    TranzfaCard(
      id: 'card_01',
      cardNumber: '4920 8819 3014 8842',
      expiryDate: '12/28',
      cvv: '849',
      cardHolderName: 'Sarah Okonjo',
      cardType: 'VIRTUAL PREMIUM',
      isGoldTier: true,
      isFrozen: false,
      monthlyLimit: 5000000.00,
      currentSpent: 420500.00,
      cashbackEarnedUsdc: 1250.80,
    ),
    TranzfaCard(
      id: 'card_02',
      cardNumber: '5399 4102 8841 9821',
      expiryDate: '09/26',
      cvv: '312',
      cardHolderName: 'Sarah Okonjo',
      cardType: 'BLACK CARD',
      isGoldTier: true,
      isFrozen: false,
      monthlyLimit: 1000000.00,
      currentSpent: 120000.00,
      cashbackEarnedUsdc: 420.50,
    ),
  ];

  List<TranzfaCard> get cards => _cards;

  void addCard(TranzfaCard card) {
    _cards.insert(0, card);
    notifyListeners();
  }

  // Yield Vaults
  final List<YieldVault> _yieldVaults = [
    YieldVault(
      assetName: 'USDC High Yield Vault',
      symbol: 'USDC',
      apy: 8.50,
      depositedAmount: 15000.00,
      totalEarnedInterest: 382.40,
    ),
    YieldVault(
      assetName: 'USDT Flex Vault',
      symbol: 'USDT',
      apy: 6.10,
      depositedAmount: 8000.00,
      totalEarnedInterest: 194.20,
    ),
    YieldVault(
      assetName: 'USDe Synthetic Yield',
      symbol: 'USDe',
      apy: 9.20,
      depositedAmount: 4500.00,
      totalEarnedInterest: 210.80,
    ),
    YieldVault(
      assetName: 'EUR Yield Vault',
      symbol: 'EUR',
      apy: 5.20,
      depositedAmount: 5000.00,
      totalEarnedInterest: 84.10,
    ),
  ];

  List<YieldVault> get yieldVaults => _yieldVaults;

  // Transaction Ledger Feed
  final List<TransactionItem> _transactions = [
    TransactionItem(
      id: 'tx_001',
      recipientName: 'Netflix Subscription',
      recipientTagOrIban: '24 Oct, 2023 • 10:45 AM',
      amount: 4500.00,
      currencyCode: 'NGN',
      currencySymbol: '₦',
      timestamp: DateTime(2023, 10, 24, 10, 45),
      isIncome: false,
      rail: RailType.speedRail,
      status: TransactionStatus.completed,
      speedMetric: 'Subscription',
    ),
    TransactionItem(
      id: 'tx_002',
      recipientName: 'Transfer to Sarah',
      recipientTagOrIban: '23 Oct, 2023 • 08:12 PM',
      amount: 120000.00,
      currencyCode: 'NGN',
      currencySymbol: '₦',
      timestamp: DateTime(2023, 10, 23, 20, 12),
      isIncome: false,
      rail: RailType.speedRail,
      status: TransactionStatus.completed,
      speedMetric: 'Instant Transfer',
    ),
    TransactionItem(
      id: 'tx_003',
      recipientName: 'Starbucks Coffee',
      recipientTagOrIban: '23 Oct, 2023 • 09:30 AM',
      amount: 2450.00,
      currencyCode: 'NGN',
      currencySymbol: '₦',
      timestamp: DateTime(2023, 10, 23, 9, 30),
      isIncome: false,
      rail: RailType.speedRail,
      status: TransactionStatus.completed,
      speedMetric: 'Card Payment',
    ),
    TransactionItem(
      id: 'tx_004',
      recipientName: 'Wallet Top-up',
      recipientTagOrIban: '22 Oct, 2023 • 02:15 PM',
      amount: 50000.00,
      currencyCode: 'NGN',
      currencySymbol: '₦',
      timestamp: DateTime(2023, 10, 22, 14, 15),
      isIncome: true,
      rail: RailType.speedRail,
      status: TransactionStatus.completed,
      speedMetric: 'Top Up',
    ),
  ];

  List<TransactionItem> get transactions => _transactions;

  // Exchange Rates Matrix
  double getExchangeRate(String from, String to) {
    if (from == to) return 1.0;
    if (from == 'USD' && to == 'EUR') return 0.915;
    if (from == 'EUR' && to == 'USD') return 1.093;
    if (from == 'USD' && to == 'GBP') return 0.785;
    if (from == 'GBP' && to == 'USD') return 1.274;
    if (from == 'USD' && to == 'USDC') return 1.00;
    if (from == 'USDC' && to == 'USD') return 1.00;
    if (from == 'BTC' && to == 'USD') return 64200.00;
    if (from == 'USD' && to == 'BTC') return 1 / 64200.00;
    return 1.0;
  }

  // Set Currency
  void setSelectedCurrency(String code) {
    _selectedCurrencyCode = code;
    notifyListeners();
  }

  // Authentication Toggle
  void login(String name, String email) {
    _isLoggedIn = true;
    _userFullName = name;
    _userEmail = email;
    _userTag = "@${name.toLowerCase().replaceAll(' ', '')}";
    notifyListeners();
  }

  void logout() {
    _isLoggedIn = false;
    notifyListeners();
  }

  // Card Freeze Toggle
  void toggleCardFreeze(String cardId) {
    final index = _cards.indexWhere((c) => c.id == cardId);
    if (index != -1) {
      _cards[index].isFrozen = !_cards[index].isFrozen;
      notifyListeners();
    }
  }

  // Send Money Execution
  Future<bool> executeSpeedTransfer({
    required String recipientName,
    required String recipientTag,
    required double amount,
    required String currencyCode,
    required RailType rail,
  }) async {
    final accountIndex = _accounts.indexWhere((a) => a.code == currencyCode);
    if (accountIndex == -1 || _accounts[accountIndex].balance < amount) {
      return false;
    }

    // Deduct Balance
    _accounts[accountIndex].balance -= amount;

    // Add Transaction
    _transactions.insert(
      0,
      TransactionItem(
        id: 'tx_${DateTime.now().millisecondsSinceEpoch}',
        recipientName: recipientName,
        recipientTagOrIban: recipientTag,
        amount: amount,
        currencyCode: currencyCode,
        currencySymbol: _accounts[accountIndex].symbol,
        timestamp: DateTime.now(),
        isIncome: false,
        rail: rail,
        status: TransactionStatus.completed,
        speedMetric: '0.4s Speed Rail',
      ),
    );

    notifyListeners();
    return true;
  }

  // Execute NIBSS NIP Interbank Transfer
  Future<TransferExecutionResult> executeNipInterbankTransfer({
    required String accountNumber,
    required String bankCode,
    required String bankName,
    required String recipientName,
    required double amount,
    String? narration,
  }) async {
    final accountIndex = _accounts.indexWhere((a) => a.code == 'NGN');
    const double fee = 10.75;
    final totalDeduction = amount + fee;

    if (accountIndex == -1 || _accounts[accountIndex].balance < totalDeduction) {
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
        message: 'Insufficient account balance for NIP transfer + fee.',
        timestamp: DateTime.now(),
      );
    }

    final result = await CoreBankingService.executeInterbankTransfer(
      accountNumber: accountNumber,
      bankCode: bankCode,
      bankName: bankName,
      recipientName: recipientName,
      amount: amount,
      narration: narration,
    );

    if (result.success) {
      _accounts[accountIndex].balance -= totalDeduction;

      final isPending = result.status == 'HELD_FOR_REVIEW' ||
          result.status == 'PENDING_VERIFICATION' ||
          result.status.contains('HOLD') ||
          result.status.contains('PENDING');

      _transactions.insert(
        0,
        TransactionItem(
          id: result.reference.isNotEmpty ? result.reference : 'TX_${DateTime.now().millisecondsSinceEpoch}',
          recipientName: recipientName,
          recipientTagOrIban: '$accountNumber • $bankName',
          amount: amount,
          currencyCode: 'NGN',
          currencySymbol: '₦',
          timestamp: DateTime.now(),
          isIncome: false,
          rail: RailType.interbankNip,
          status: isPending ? TransactionStatus.pending : TransactionStatus.completed,
          speedMetric: isPending ? 'CBN Fraud Review' : 'NIBSS NIP 0.4s',
        ),
      );

      notifyListeners();
    }

    return result;
  }

  void resolvePendingTransaction(String ref, {bool approved = true}) {
    final index = _transactions.indexWhere((tx) => tx.id == ref);
    if (index != -1) {
      final oldTx = _transactions[index];

      if (!approved) {
        // AUTOMATIC REFUND: Money sent back to user's NGN account balance!
        final accountIndex = _accounts.indexWhere((a) => a.code == 'NGN');
        if (accountIndex != -1) {
          const double fee = 10.75;
          _accounts[accountIndex].balance += (oldTx.amount + fee);
        }
      }

      _transactions[index] = TransactionItem(
        id: oldTx.id,
        recipientName: oldTx.recipientName,
        recipientTagOrIban: oldTx.recipientTagOrIban,
        amount: oldTx.amount,
        currencyCode: oldTx.currencyCode,
        currencySymbol: oldTx.currencySymbol,
        timestamp: oldTx.timestamp,
        isIncome: oldTx.isIncome,
        rail: oldTx.rail,
        status: approved ? TransactionStatus.completed : TransactionStatus.declined,
        speedMetric: approved ? 'Verified & Cleared' : 'REJECTED • REFUNDED TO BALANCE',
        category: oldTx.category,
      );
      notifyListeners();
    }
  }

  // FX / Crypto Swap Execution
  Future<bool> executeCryptoSwap({
    String? fromCode,
    String? fromAsset,
    String? toCode,
    String? toAsset,
    required double fromAmount,
    double? toAmount,
  }) async {
    final srcCode = fromCode ?? fromAsset ?? 'USD';
    final destCode = toCode ?? toAsset ?? 'EUR';
    final destAmount = toAmount ?? (fromAmount * getExchangeRate(srcCode, destCode));

    final fromIndex = _accounts.indexWhere((a) => a.code == srcCode);
    final toIndex = _accounts.indexWhere((a) => a.code == destCode);

    if (fromIndex == -1 || _accounts[fromIndex].balance < fromAmount) {
      return false;
    }

    _accounts[fromIndex].balance -= fromAmount;
    if (toIndex != -1) {
      _accounts[toIndex].balance += destAmount;
    }

    notifyListeners();
    return true;
  }

  // Execute VTU Payment (Airtime, Data, Electricity, Cable TV)
  Future<bool> executeVtuPayment({
    required String title,
    required String subtitle,
    required double amount,
    required String currencyCode,
    required String category,
  }) async {
    final accountIndex = _accounts.indexWhere((a) => a.code == currencyCode);
    if (accountIndex == -1 || _accounts[accountIndex].balance < amount) {
      return false;
    }

    // Deduct Balance
    _accounts[accountIndex].balance -= amount;

    // Insert Transaction
    _transactions.insert(
      0,
      TransactionItem(
        id: 'vtu_${DateTime.now().millisecondsSinceEpoch}',
        recipientName: title,
        recipientTagOrIban: subtitle,
        amount: amount,
        currencyCode: currencyCode,
        currencySymbol: _accounts[accountIndex].symbol,
        timestamp: DateTime.now(),
        isIncome: false,
        rail: RailType.speedRail,
        status: TransactionStatus.completed,
        speedMetric: '$category VTU',
      ),
    );

    notifyListeners();
    return true;
  }

  // ── TRANZFA PRIVATE SECTION & SHIELD SECURITY ──
  bool _isPrivacyEnabled = false;
  bool get isPrivacyEnabled => _isPrivacyEnabled;
  bool get isTranzfaPrivacyEnabled => _isPrivacyEnabled;

  void togglePrivacyMode([bool? forceState]) {
    _isPrivacyEnabled = forceState ?? !_isPrivacyEnabled;
    notifyListeners();
  }

  final TranzfaSecuritySettings _tranzfaSecurity = TranzfaSecuritySettings(
    isAntiFraudShieldActive: true,
    isShakeToHideActive: true,
    isBiometricsForVaultRequired: true,
    vaultPin: '1234',
  );

  TranzfaSecuritySettings get tranzfaSecurity => _tranzfaSecurity;

  final List<TranzfaPrivateVaultItem> _tranzfaPrivateVaults = [
    TranzfaPrivateVaultItem(
      id: 'vault_01',
      title: 'Confidential Reserve',
      subtitle: 'OFF-THE-GRID EMERGENCY VAULT',
      balance: 1540000.00,
      currencySymbol: '₦',
      category: 'Secret Vault',
    ),
    TranzfaPrivateVaultItem(
      id: 'vault_02',
      title: 'Offshore USD Nest',
      subtitle: 'PRIVATE STABLECOIN SAVINGS',
      balance: 12500.00,
      currencySymbol: '\$',
      category: 'Offshore',
    ),
    TranzfaPrivateVaultItem(
      id: 'vault_03',
      title: 'Discreet Gold Asset',
      subtitle: 'PROTECTED WEALTH REFUGE',
      balance: 450000.00,
      currencySymbol: '₦',
      category: 'Asset',
    ),
  ];

  List<TranzfaPrivateVaultItem> get tranzfaPrivateVaults => _tranzfaPrivateVaults;

  double get totalPrivateVaultBalanceNgn {
    double total = 0.0;
    for (var v in _tranzfaPrivateVaults) {
      if (v.currencySymbol == '₦') {
        total += v.balance;
      } else if (v.currencySymbol == '\$') {
        total += v.balance * 1600.0; // USD to NGN rate
      }
    }
    return total;
  }

  void updateTranzfaSecuritySettings({
    bool? isAntiFraudShieldActive,
    bool? isShakeToHideActive,
    bool? isBiometricsForVaultRequired,
    String? vaultPin,
  }) {
    if (isAntiFraudShieldActive != null) _tranzfaSecurity.isAntiFraudShieldActive = isAntiFraudShieldActive;
    if (isShakeToHideActive != null) _tranzfaSecurity.isShakeToHideActive = isShakeToHideActive;
    if (isBiometricsForVaultRequired != null) _tranzfaSecurity.isBiometricsForVaultRequired = isBiometricsForVaultRequired;
    if (vaultPin != null && vaultPin.length == 4) _tranzfaSecurity.vaultPin = vaultPin;
    notifyListeners();
  }


  bool depositToPrivateVault(String vaultId, double amount) {
    final accountIndex = _accounts.indexWhere((a) => a.code == 'NGN');
    if (accountIndex == -1 || _accounts[accountIndex].balance < amount) return false;

    final vaultIndex = _tranzfaPrivateVaults.indexWhere((v) => v.id == vaultId);
    if (vaultIndex == -1) return false;

    _accounts[accountIndex].balance -= amount;
    _tranzfaPrivateVaults[vaultIndex].balance += amount;

    notifyListeners();
    return true;
  }

  bool withdrawFromPrivateVault(String vaultId, double amount) {
    final vaultIndex = _tranzfaPrivateVaults.indexWhere((v) => v.id == vaultId);
    if (vaultIndex == -1 || _tranzfaPrivateVaults[vaultIndex].balance < amount) return false;

    final accountIndex = _accounts.indexWhere((a) => a.code == 'NGN');
    if (accountIndex == -1) return false;

    _tranzfaPrivateVaults[vaultIndex].balance -= amount;
    _accounts[accountIndex].balance += amount;

    notifyListeners();
    return true;
  }

  // ── TRANZFA GLOBAL STATE & INTEGRATION ──
  GlobalDashboardData _globalDashboard = GlobalDashboardData(
    userId: 'usr_001',
    accountHolderName: 'Sarah Okonjo',
    status: 'ACTIVE',
    totalUsdEquivalent: 77081.80,
    availableBalanceUsd: 76081.80,
    pendingBalanceUsd: 1000.00,
    usdAccountBalance: 48920.50,
    stablecoinBalanceTotal: 28161.30,
    stablecoins: [
      StablecoinBalanceItem(code: 'USDC', name: 'USD Coin', balance: 15420.80, symbol: '\$'),
      StablecoinBalanceItem(code: 'USDT', name: 'Tether USD', balance: 8240.50, symbol: '\$'),
      StablecoinBalanceItem(code: 'USDe', name: 'Ethena USDe', balance: 4500.00, symbol: '\$'),
    ],
    localEquivalent: LocalEquivalentItem(code: 'NGN', symbol: '₦', amount: 115044586.50, rate: 1492.50),
  );

  GlobalDashboardData get globalDashboard => _globalDashboard;

  GlobalUsdAccountProfile _globalUsdAccount = GlobalUsdAccountProfile(
    accountHolderName: 'Sarah Okonjo',
    status: 'ACTIVE',
    accountNumber: '49201938102',
    routingNumber: '021000021',
    bankName: 'Choice Bank & Trust (USA)',
    swiftCode: 'CHUSUS33',
    supportedRails: ['ACH', 'FEDWIRE', 'SWIFT', 'TRANZFA_DIRECT'],
    depositInstructions: 'Use your unique Routing (021000021) and Account number for USD direct deposits from any US bank.',
    receivingLimitDaily: 50000.00,
    transactionLimitSingle: 25000.00,
  );

  GlobalUsdAccountProfile get globalUsdAccount => _globalUsdAccount;

  final List<SupportedGlobalAsset> _globalAssets = [
    SupportedGlobalAsset(code: 'USD', name: 'US Dollar Fiat', symbol: '\$', type: 'FIAT', isEnabled: true),
    SupportedGlobalAsset(code: 'USDC', name: 'USD Coin Stablecoin', symbol: '\$', type: 'STABLECOIN', isEnabled: true),
    SupportedGlobalAsset(code: 'USDT', name: 'Tether USD', symbol: '\$', type: 'STABLECOIN', isEnabled: true),
    SupportedGlobalAsset(code: 'USDe', name: 'Ethena USDe Synthetic', symbol: '\$', type: 'STABLECOIN', isEnabled: true),
    SupportedGlobalAsset(code: 'NGN', name: 'Nigerian Naira', symbol: '₦', type: 'FIAT', isEnabled: true),
  ];

  List<SupportedGlobalAsset> get globalAssets => _globalAssets;

  final List<SupportedBlockchainNetwork> _globalNetworks = [
    SupportedBlockchainNetwork(networkId: 'solana', name: 'Solana (SPL)', isEnabled: true, feeUsd: 0.10, warningMessage: 'Only send supported SPL tokens on Solana.'),
    SupportedBlockchainNetwork(networkId: 'ethereum', name: 'Ethereum (ERC-20)', isEnabled: true, feeUsd: 2.50, warningMessage: 'Requires high gas fees. Ensure address is valid ERC-20.'),
    SupportedBlockchainNetwork(networkId: 'polygon', name: 'Polygon PoS', isEnabled: true, feeUsd: 0.05, warningMessage: 'Fast & low cost Layer 2 network.'),
    SupportedBlockchainNetwork(networkId: 'base', name: 'Base Layer 2', isEnabled: true, feeUsd: 0.05, warningMessage: 'Coinbase L2 network.'),
  ];

  List<SupportedBlockchainNetwork> get globalNetworks => _globalNetworks;

  Future<void> refreshGlobalDashboard() async {
    final res = await ApiService.fetchGlobalDashboard();
    if (res['success'] == true && res['data'] != null) {
      final d = res['data'];
      final List<dynamic> rawCoins = d['stablecoins'] ?? [];
      final localEq = d['localEquivalent'] ?? {};

      _globalDashboard = GlobalDashboardData(
        userId: d['userId'] ?? 'usr_001',
        accountHolderName: d['accountHolderName'] ?? 'Sarah Okonjo',
        status: d['status'] ?? 'ACTIVE',
        totalUsdEquivalent: (d['totalUsdEquivalent'] as num?)?.toDouble() ?? _globalDashboard.totalUsdEquivalent,
        availableBalanceUsd: (d['availableBalanceUsd'] as num?)?.toDouble() ?? _globalDashboard.availableBalanceUsd,
        pendingBalanceUsd: (d['pendingBalanceUsd'] as num?)?.toDouble() ?? _globalDashboard.pendingBalanceUsd,
        usdAccountBalance: (d['usdAccountBalance'] as num?)?.toDouble() ?? _globalDashboard.usdAccountBalance,
        stablecoinBalanceTotal: (d['stablecoinBalanceTotal'] as num?)?.toDouble() ?? _globalDashboard.stablecoinBalanceTotal,
        stablecoins: rawCoins.map((c) => StablecoinBalanceItem(
          code: c['code'] ?? 'USDC',
          name: c['name'] ?? 'USD Coin',
          balance: (c['balance'] as num?)?.toDouble() ?? 0.0,
          symbol: c['symbol'] ?? '\$',
        )).toList(),
        localEquivalent: LocalEquivalentItem(
          code: localEq['code'] ?? 'NGN',
          symbol: localEq['symbol'] ?? '₦',
          amount: (localEq['amount'] as num?)?.toDouble() ?? 0.0,
          rate: (localEq['rate'] as num?)?.toDouble() ?? 1492.50,
        ),
      );
      notifyListeners();
    }
  }

  Future<FxQuoteItem?> requestFxQuote({
    required String sourceCurrency,
    required String destinationCurrency,
    required double amount,
  }) async {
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
        spread: q['spread'] ?? '0.1%',
        expiresAt: DateTime.tryParse(q['expiresAt'] ?? '') ?? DateTime.now().add(const Duration(seconds: 60)),
        status: q['status'] ?? 'ACTIVE',
      );
    }
    return null;
  }

  Future<bool> executeFxConversion(String quoteId) async {
    final res = await ApiService.executeFxConversion(quoteId: quoteId);
    if (res['success'] == true) {
      await refreshGlobalDashboard();
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<Map<String, dynamic>> executeGlobalTransfer({
    required String recipientType,
    required String recipient,
    required double amount,
    required String currency,
    String network = 'solana',
    Map<String, dynamic>? bankDetails,
    String memo = '',
  }) async {
    final res = await ApiService.executeGlobalTransfer(
      recipientType: recipientType,
      recipient: recipient,
      amount: amount,
      currency: currency,
      network: network,
      bankDetails: bankDetails,
      memo: memo,
    );
    if (res['success'] == true) {
      await refreshGlobalDashboard();
    }
    return res;
  }

  Future<Map<String, dynamic>> executeStablecoinWithdrawal({
    required String asset,
    required String network,
    required String walletAddress,
    required double amount,
  }) async {
    final res = await ApiService.executeStablecoinWithdrawal(
      asset: asset,
      network: network,
      walletAddress: walletAddress,
      amount: amount,
    );
    if (res['success'] == true) {
      await refreshGlobalDashboard();
    }
    return res;
  }
}


