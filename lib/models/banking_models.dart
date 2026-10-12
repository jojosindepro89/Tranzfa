enum AccountType { fiat, crypto, stablecoin }
enum RailType { speedRail, swift, sepa, p2pTag, interbankNip }
enum TransactionStatus { completed, inTransit, pending, declined }

class CurrencyAccount {
  final String id;
  final String code;
  final String name;
  final String symbol;
  final String flag;
  double balance;
  final AccountType type;
  final String accountNumber;
  final String routingOrIban;

  CurrencyAccount({
    required this.id,
    required this.code,
    required this.name,
    required this.symbol,
    required this.flag,
    required this.balance,
    required this.type,
    required this.accountNumber,
    required this.routingOrIban,
  });
}

class TransactionItem {
  final String id;
  final String recipientName;
  final String recipientTagOrIban;
  final double amount;
  final String currencyCode;
  final String currencySymbol;
  final DateTime timestamp;
  final bool isIncome;
  final RailType rail;
  final TransactionStatus status;
  final String speedMetric; // e.g. "1.2 sec" or "ISO20022"
  final String category;

  TransactionItem({
    required this.id,
    required this.recipientName,
    required this.recipientTagOrIban,
    required this.amount,
    required this.currencyCode,
    required this.currencySymbol,
    required this.timestamp,
    required this.isIncome,
    required this.rail,
    required this.status,
    required this.speedMetric,
    this.category = "General",
  });
}

class TranzfaCard {
  final String id;
  final String cardHolderName;
  final String cardNumber;
  final String expiryDate;
  final String cvv;
  final String cardType; // "VIP Obsidian Emerald" or "VIP Pure Gold"
  final bool isGoldTier;
  bool isFrozen;
  double monthlyLimit;
  double currentSpent;
  double cashbackEarnedUsdc;

  TranzfaCard({
    required this.id,
    required this.cardHolderName,
    required this.cardNumber,
    required this.expiryDate,
    required this.cvv,
    required this.cardType,
    required this.isGoldTier,
    this.isFrozen = false,
    required this.monthlyLimit,
    required this.currentSpent,
    required this.cashbackEarnedUsdc,
  });
}

class YieldVault {
  final String assetName;
  final String symbol;
  final double apy;
  double depositedAmount;
  double totalEarnedInterest;

  YieldVault({
    required this.assetName,
    required this.symbol,
    required this.apy,
    required this.depositedAmount,
    required this.totalEarnedInterest,
  });
}

class GlobalBankDetails {
  final String usdAccountNumber;
  final String usdRoutingNumber;
  final String usdBankName;
  final String usdSwiftCode;
  final String eurIban;
  final String eurBicSwift;
  final String eurBankName;
  final String beneficiaryName;

  GlobalBankDetails({
    required this.usdAccountNumber,
    required this.usdRoutingNumber,
    required this.usdBankName,
    required this.usdSwiftCode,
    required this.eurIban,
    required this.eurBicSwift,
    required this.eurBankName,
    required this.beneficiaryName,
  });
}

enum KycTierLevel { tier1, tier2, tier3 }

enum KycVerificationStatus { unverified, pending, verified }

class KycTierInfo {
  final KycTierLevel level;
  final String title;
  final String badgeText;
  final String description;
  final double dailyLimit;
  final double singleLimit;
  final double maxBalance; // -1 for unlimited
  final List<String> requirements;
  final List<String> perks;
  final KycVerificationStatus status;

  KycTierInfo({
    required this.level,
    required this.title,
    required this.badgeText,
    required this.description,
    required this.dailyLimit,
    required this.singleLimit,
    required this.maxBalance,
    required this.requirements,
    required this.perks,
    required this.status,
  });
}

class TranzfaPrivateVaultItem {
  final String id;
  final String title;
  final String subtitle;
  double balance;
  final String currencySymbol;
  final String category;
  final bool isHiddenFromPublic;

  TranzfaPrivateVaultItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.balance,
    required this.currencySymbol,
    required this.category,
    this.isHiddenFromPublic = true,
  });
}

class TranzfaSecuritySettings {
  bool isAntiFraudShieldActive;
  bool isShakeToHideActive;
  bool isBiometricsForVaultRequired;
  String vaultPin;

  TranzfaSecuritySettings({
    this.isAntiFraudShieldActive = true,
    this.isShakeToHideActive = true,
    this.isBiometricsForVaultRequired = true,
    this.vaultPin = '1234',
  });
}

class GlobalDashboardData {
  final String userId;
  final String accountHolderName;
  final String status;
  final double totalUsdEquivalent;
  final double availableBalanceUsd;
  final double pendingBalanceUsd;
  final double usdAccountBalance;
  final double stablecoinBalanceTotal;
  final List<StablecoinBalanceItem> stablecoins;
  final LocalEquivalentItem localEquivalent;

  GlobalDashboardData({
    required this.userId,
    required this.accountHolderName,
    required this.status,
    required this.totalUsdEquivalent,
    required this.availableBalanceUsd,
    required this.pendingBalanceUsd,
    required this.usdAccountBalance,
    required this.stablecoinBalanceTotal,
    required this.stablecoins,
    required this.localEquivalent,
  });
}

class StablecoinBalanceItem {
  final String code;
  final String name;
  final double balance;
  final String symbol;

  StablecoinBalanceItem({
    required this.code,
    required this.name,
    required this.balance,
    required this.symbol,
  });
}

class LocalEquivalentItem {
  final String code;
  final String symbol;
  final double amount;
  final double rate;

  LocalEquivalentItem({
    required this.code,
    required this.symbol,
    required this.amount,
    required this.rate,
  });
}

class GlobalUsdAccountProfile {
  final String accountHolderName;
  final String status;
  final String accountNumber;
  final String routingNumber;
  final String bankName;
  final String swiftCode;
  final List<String> supportedRails;
  final String depositInstructions;
  final double receivingLimitDaily;
  final double transactionLimitSingle;

  GlobalUsdAccountProfile({
    required this.accountHolderName,
    required this.status,
    required this.accountNumber,
    required this.routingNumber,
    required this.bankName,
    required this.swiftCode,
    required this.supportedRails,
    required this.depositInstructions,
    required this.receivingLimitDaily,
    required this.transactionLimitSingle,
  });
}

class SupportedGlobalAsset {
  final String code;
  final String name;
  final String symbol;
  final String type; // 'FIAT' or 'STABLECOIN'
  final bool isEnabled;

  SupportedGlobalAsset({
    required this.code,
    required this.name,
    required this.symbol,
    required this.type,
    required this.isEnabled,
  });
}

class SupportedBlockchainNetwork {
  final String networkId;
  final String name;
  final bool isEnabled;
  final double feeUsd;
  final String warningMessage;

  SupportedBlockchainNetwork({
    required this.networkId,
    required this.name,
    required this.isEnabled,
    required this.feeUsd,
    required this.warningMessage,
  });
}

class FxQuoteItem {
  final String quoteId;
  final String sourceCurrency;
  final String destinationCurrency;
  final double sourceAmount;
  final double destinationAmount;
  final double exchangeRate;
  final double fee;
  final String spread;
  final DateTime expiresAt;
  final String status;

  FxQuoteItem({
    required this.quoteId,
    required this.sourceCurrency,
    required this.destinationCurrency,
    required this.sourceAmount,
    required this.destinationAmount,
    required this.exchangeRate,
    required this.fee,
    required this.spread,
    required this.expiresAt,
    required this.status,
  });
}

class GlobalRiskAlertItem {
  final String id;
  final String userId;
  final String type;
  final double amount;
  final String currency;
  final String recipient;
  final String riskLevel; // 'LOW', 'MEDIUM', 'HIGH', 'REVIEW_REQUIRED'
  final String status;
  final String createdAt;

  GlobalRiskAlertItem({
    required this.id,
    required this.userId,
    required this.type,
    required this.amount,
    required this.currency,
    required this.recipient,
    required this.riskLevel,
    required this.status,
    required this.createdAt,
  });
}





