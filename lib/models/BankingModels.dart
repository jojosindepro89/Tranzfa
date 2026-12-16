import 'dart:typed_data';

enum AccountType { fiat, crypto, stablecoin, savings, current }

enum RailType {
  ownAccount,
  intraBank,
  interbankNip,
  phoneTransfer,
  bulkTransfer,
  international,
  swift,
  sepa,
}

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
  final String speedMetric;
  final String category;
  final String accountId;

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
    this.category = 'Transfer',
    this.accountId = 'accNgnSavings',
  });
}

class TranzfaCard {
  final String id;
  final String cardHolderName;
  final String cardNumber;
  final String expiryDate;
  final String cvv;
  final String cardType;
  final String brand; // VERVE, MASTERCARD, VISA
  String fundingCurrency; // NGN, USD, USDC, USDT
  final bool isVirtual;
  final bool isGoldTier;
  bool isFrozen;
  bool isActivated;
  bool atmEnabled;
  bool posEnabled;
  bool webEnabled;
  bool internationalEnabled;
  double dailyLimit;
  double monthlyLimit;
  double atmLimit;
  double posLimit;
  double webLimit;
  double currentSpent;
  double cashbackBalanceUsd;
  int rewardPoints;

  TranzfaCard({
    required this.id,
    required this.cardHolderName,
    required this.cardNumber,
    required this.expiryDate,
    required this.cvv,
    required this.cardType,
    this.brand = 'VERVE',
    this.fundingCurrency = 'NGN',
    this.isVirtual = false,
    this.isGoldTier = false,
    this.isFrozen = false,
    this.isActivated = true,
    this.atmEnabled = true,
    this.posEnabled = true,
    this.webEnabled = true,
    this.internationalEnabled = false,
    this.dailyLimit = 500000,
    required this.monthlyLimit,
    this.atmLimit = 100000,
    this.posLimit = 500000,
    this.webLimit = 300000,
    required this.currentSpent,
    this.cashbackBalanceUsd = 0.0,
    this.rewardPoints = 0,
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

class GlobalBankDetails {
  final String usdAccountNumber;
  final String usdRoutingNumber;
  final String usdBankName;
  final String usdSwiftCode;
  final String eurIban;
  final String eurBicSwift;
  final String eurBankName;
  final String gbpAccountNumber;
  final String gbpSortCode;
  final String gbpBankName;
  final String beneficiaryName;

  const GlobalBankDetails({
    required this.usdAccountNumber,
    required this.usdRoutingNumber,
    required this.usdBankName,
    required this.usdSwiftCode,
    required this.eurIban,
    required this.eurBicSwift,
    required this.eurBankName,
    this.gbpAccountNumber = '',
    this.gbpSortCode = '',
    this.gbpBankName = 'Not provisioned',
    required this.beneficiaryName,
  });
}

class TranzfaSecuritySettings {
  bool isAntiFraudShieldActive;
  bool isShakeToHideActive;
  bool isBiometricsForVaultRequired;

  TranzfaSecuritySettings({
    this.isAntiFraudShieldActive = true,
    this.isShakeToHideActive = true,
    this.isBiometricsForVaultRequired = true,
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

class BeneficiaryItem {
  final String id;
  final String name;
  final String accountNumber;
  final String bankCode;
  final String bankName;
  final String phoneNumber;
  final bool isIntraBank;

  const BeneficiaryItem({
    required this.id,
    required this.name,
    required this.accountNumber,
    required this.bankCode,
    required this.bankName,
    this.phoneNumber = '',
    this.isIntraBank = false,
  });
}

class StandingInstructionItem {
  final String id;
  final String recipientName;
  final String accountNumber;
  final String bankName;
  final double amount;
  final String frequency;
  final String nextRunDate;
  final bool isActive;

  const StandingInstructionItem({
    required this.id,
    required this.recipientName,
    required this.accountNumber,
    required this.bankName,
    required this.amount,
    required this.frequency,
    required this.nextRunDate,
    this.isActive = true,
  });

  StandingInstructionItem copyWith({bool? isActive}) => StandingInstructionItem(
        id: id,
        recipientName: recipientName,
        accountNumber: accountNumber,
        bankName: bankName,
        amount: amount,
        frequency: frequency,
        nextRunDate: nextRunDate,
        isActive: isActive ?? this.isActive,
      );
}

class CardlessPaycodeItem {
  final String id;
  final String paycode;
  final String cashoutPin;
  final double amount;
  final String channel;
  final DateTime expiresAt;
  final String status;

  const CardlessPaycodeItem({
    required this.id,
    required this.paycode,
    required this.cashoutPin,
    required this.amount,
    required this.channel,
    required this.expiresAt,
    this.status = 'ACTIVE',
  });
}

class DisputeTicketItem {
  final String id;
  final String reference;
  final String category;
  final String description;
  final double amount;
  final String status;
  final DateTime createdAt;

  const DisputeTicketItem({
    required this.id,
    required this.reference,
    required this.category,
    required this.description,
    required this.amount,
    this.status = 'OPEN',
    required this.createdAt,
  });
}

class ScheduledBillItem {
  final String id;
  final String title;
  final String dueText;
  final double amount;
  final String currencySymbol;
  final String category;
  final bool autoPayEnabled;

  const ScheduledBillItem({
    required this.id,
    required this.title,
    required this.dueText,
    required this.amount,
    this.currencySymbol = '₦',
    required this.category,
    this.autoPayEnabled = true,
  });
}

class BillHistoryItem {
  final String id;
  final String title;
  final String subtitle;
  final double amount;
  final String currencySymbol;
  final String category;
  final String status;
  final DateTime timestamp;

  const BillHistoryItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.amount,
    this.currencySymbol = '₦',
    required this.category,
    this.status = 'Completed',
    required this.timestamp,
  });
}

class InvoiceLineItem {
  final String description;
  final int quantity;
  final double unitPrice;

  const InvoiceLineItem({
    required this.description,
    this.quantity = 1,
    required this.unitPrice,
  });

  double get total => quantity * unitPrice;
}

class TranzfaInvoice {
  final String id;
  final String invoiceNumber;
  final String customerName;
  final String customerContact;
  final String summary;
  final List<InvoiceLineItem> items;
  final double totalAmount;
  final String dueDateText;
  String status;
  final DateTime createdAt;
  final String paymentLink;
  final String businessName;
  final String notes;
  final Uint8List? businessLogoBytes;

  TranzfaInvoice({
    required this.id,
    required this.invoiceNumber,
    required this.customerName,
    this.customerContact = '',
    required this.summary,
    required this.items,
    required this.totalAmount,
    required this.dueDateText,
    this.status = 'PENDING',
    required this.createdAt,
    required this.paymentLink,
    this.businessName = 'Tranzfa Merchant',
    this.notes = '',
    this.businessLogoBytes,
  });
}

enum SavingsPlanType { target, safeLock }

class TranzfaSavingsPlan {
  final String id;
  final String title;
  final SavingsPlanType type;
  double savedAmount;
  final double targetAmount;
  final int targetMonths;
  final DateTime createdAt;
  final DateTime maturityDate;
  final bool isLocked;
  final double earlyBreakPenaltyPercent;
  String status; // ACTIVE, MATURED, BROKEN, COMPLETED

  TranzfaSavingsPlan({
    required this.id,
    required this.title,
    required this.type,
    required this.savedAmount,
    required this.targetAmount,
    required this.targetMonths,
    required this.createdAt,
    required this.maturityDate,
    required this.isLocked,
    this.earlyBreakPenaltyPercent = 10.0,
    this.status = 'ACTIVE',
  });

  bool isMaturedAt(DateTime now) => !now.isBefore(maturityDate);
  bool get isMatured => isMaturedAt(DateTime.now());
  bool get hasEarlyPenalty => isLocked && !isMatured;

  double effectivePenaltyPercentAt(DateTime now) =>
      (isLocked && !isMaturedAt(now)) ? earlyBreakPenaltyPercent : 0.0;

  double get progress => targetAmount > 0
      ? (savedAmount / targetAmount).clamp(0.0, 1.0)
      : (savedAmount > 0 ? 1.0 : 0.0);

  int daysRemainingAt(DateTime now) {
    final diff = maturityDate.difference(now).inDays;
    return diff < 0 ? 0 : diff;
  }

  String get formattedMaturityMonth {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[maturityDate.month - 1]} ${maturityDate.year}';
  }

  static double recommendedPenaltyPercentForMonths(int months) {
    if (months <= 3) return 5.0;
    if (months <= 9) return 10.0;
    return 15.0;
  }
}

class SavingsWithdrawalResult {
  final bool success;
  final double grossAmount;
  final double penaltyAmount;
  final double penaltyPercent;
  final double netCredited;
  final bool wasEarlyBreak;
  final String message;

  const SavingsWithdrawalResult({
    required this.success,
    required this.grossAmount,
    required this.penaltyAmount,
    required this.penaltyPercent,
    required this.netCredited,
    required this.wasEarlyBreak,
    required this.message,
  });
}
