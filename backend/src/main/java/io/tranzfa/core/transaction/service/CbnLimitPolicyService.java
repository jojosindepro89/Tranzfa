package io.tranzfa.core.transaction.service;

import io.tranzfa.core.account.model.entity.Account;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.model.enums.KycTier;
import io.tranzfa.core.common.exception.ValidationException;
import io.tranzfa.core.config.CbnComplianceProperties;
import io.tranzfa.core.transaction.repository.BankTransactionRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;

/**
 * Enforces Central Bank of Nigeria (CBN) Three-Tier Risk-Based KYC limits,
 * single-transaction caps, and the 24-hour ₦20,000 device-switch cooling-off cap.
 */
@Service
@RequiredArgsConstructor
public class CbnLimitPolicyService {

    private static final ZoneId NIGERIA_ZONE = ZoneId.of("Africa/Lagos");

    private final CbnComplianceProperties cbnProperties;
    private final BankTransactionRepository bankTransactionRepository;

    public void validateOutflowAllowed(Customer customer, Account account, long amountMinor) {
        if (amountMinor <= 0) {
            throw new ValidationException("Transaction amount must be greater than zero.");
        }

        KycTier tier = customer.getKycTier() != null ? customer.getKycTier() : KycTier.TIER_1;
        long singleLimitMinor = resolveSingleTxLimitMinor(tier);
        if (amountMinor > singleLimitMinor) {
            throw new ValidationException(String.format(
                    "Transaction exceeds your %s CBN single-transaction limit of ₦%,.2f.",
                    tier.name(), BigDecimal.valueOf(singleLimitMinor, 2)));
        }

        long effectiveDailyLimitMinor = resolveEffectiveDailyLimitMinor(customer, account, tier);
        Instant startOfLagosDay = LocalDate.now(NIGERIA_ZONE).atStartOfDay(NIGERIA_ZONE).toInstant();
        long spentTodayMinor = bankTransactionRepository.sumDailyDebitMinor(account.getId(), startOfLagosDay);

        if (spentTodayMinor + amountMinor > effectiveDailyLimitMinor) {
            throw new ValidationException(String.format(
                    "Daily limit exceeded. Effective limit is ₦%,.2f (used today: ₦%,.2f).",
                    BigDecimal.valueOf(effectiveDailyLimitMinor, 2),
                    BigDecimal.valueOf(spentTodayMinor, 2)));
        }
    }

    public boolean exceedsMaxCumulativeBalance(Customer customer, Account account, long inflowMinor) {
        KycTier tier = customer.getKycTier() != null ? customer.getKycTier() : KycTier.TIER_1;
        long maxBalanceMinor = resolveMaxBalanceMinor(tier);
        if (maxBalanceMinor < 0) {
            return false;
        }
        return (account.getAvailableBalance() + inflowMinor) > maxBalanceMinor;
    }

    public long resolveEffectiveDailyLimitMinor(Customer customer, Account account, KycTier tier) {
        long tierDailyMinor = resolveDailyLimitMinor(tier);
        long accountDailyMinor = account.getDailyLimit() != null ? account.getDailyLimit() : tierDailyMinor;
        long limit = Math.min(tierDailyMinor, accountDailyMinor);

        if (cbnProperties.enforceDeviceSwitchCooldown() && customer.getLastDeviceSwitchAt() != null) {
            int cooldownHours = Math.max(1, cbnProperties.deviceSwitchCooldownHours());
            long hoursSinceSwitch = Duration.between(customer.getLastDeviceSwitchAt(), Instant.now()).toHours();
            if (hoursSinceSwitch < cooldownHours) {
                long cooldownCapMinor = toMinor(cbnProperties.deviceSwitchCooldownLimitNgn());
                limit = Math.min(limit, cooldownCapMinor);
            }
        }
        return limit;
    }

    public long resolveSingleTxLimitMinor(KycTier tier) {
        return switch (tier) {
            case TIER_1 -> toMinorOrDefault(cbnProperties.tier1SingleLimitNgn(), tier.getDefaultSingleTxLimitMinor());
            case TIER_2 -> toMinorOrDefault(cbnProperties.tier2SingleLimitNgn(), tier.getDefaultSingleTxLimitMinor());
            case TIER_3 -> toMinorOrDefault(cbnProperties.tier3SingleLimitNgn(), tier.getDefaultSingleTxLimitMinor());
        };
    }

    public long resolveDailyLimitMinor(KycTier tier) {
        return switch (tier) {
            case TIER_1 -> toMinorOrDefault(cbnProperties.tier1DailyLimitNgn(), tier.getDefaultDailyLimitMinor());
            case TIER_2 -> toMinorOrDefault(cbnProperties.tier2DailyLimitNgn(), tier.getDefaultDailyLimitMinor());
            case TIER_3 -> toMinorOrDefault(cbnProperties.tier3DailyLimitNgn(), tier.getDefaultDailyLimitMinor());
        };
    }

    public long resolveMaxBalanceMinor(KycTier tier) {
        return switch (tier) {
            case TIER_1 -> toMinorOrDefault(cbnProperties.tier1MaxBalanceNgn(), tier.getMaxCumulativeBalanceMinor());
            case TIER_2 -> toMinorOrDefault(cbnProperties.tier2MaxBalanceNgn(), tier.getMaxCumulativeBalanceMinor());
            case TIER_3 -> -1L;
        };
    }

    private long toMinorOrDefault(double configuredNgn, long fallbackMinor) {
        return configuredNgn > 0 ? toMinor(configuredNgn) : fallbackMinor;
    }

    private long toMinor(double ngn) {
        return BigDecimal.valueOf(ngn).movePointRight(2).longValue();
    }
}
