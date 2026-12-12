package io.tranzfa.core.auth.model.enums;

import io.tranzfa.core.common.model.Money;

/**
 * CBN Risk-Based Three-Tier KYC limits in minor units (kobo).
 */
public enum KycTier {

    /**
     * Tier 1 (Minimal KYC / BVN or NIN): ₦50,000 single & daily limit, ₦300,000 cumulative balance cap.
     */
    TIER_1(1, 5_000_000L, 5_000_000L, 30_000_000L),

    /**
     * Tier 2 (BVN + NIN + Photo ID + Address): ₦200,000 single & daily limit, ₦500,000 cumulative balance cap.
     */
    TIER_2(2, 20_000_000L, 20_000_000L, 50_000_000L),

    /**
     * Tier 3 (Full CDD): ₦5,000,000 single limit, ₦10,000,000 daily limit, unlimited cumulative balance.
     */
    TIER_3(3, 1_000_000_000L, 500_000_000L, -1L);

    private final int tierLevel;
    private final long defaultDailyLimitMinor;
    private final long defaultSingleTxLimitMinor;
    private final long maxCumulativeBalanceMinor;

    KycTier(int tierLevel, long defaultDailyLimitMinor, long defaultSingleTxLimitMinor, long maxCumulativeBalanceMinor) {
        this.tierLevel = tierLevel;
        this.defaultDailyLimitMinor = defaultDailyLimitMinor;
        this.defaultSingleTxLimitMinor = defaultSingleTxLimitMinor;
        this.maxCumulativeBalanceMinor = maxCumulativeBalanceMinor;
    }

    public int getTierLevel() {
        return tierLevel;
    }

    public long getDefaultDailyLimitMinor() {
        return defaultDailyLimitMinor;
    }

    public long getDefaultSingleTxLimitMinor() {
        return defaultSingleTxLimitMinor;
    }

    /**
     * Returns max cumulative account balance in kobo, or -1 if unlimited (Tier 3 per CBN policy).
     */
    public long getMaxCumulativeBalanceMinor() {
        return maxCumulativeBalanceMinor;
    }

    public boolean hasUnlimitedBalance() {
        return maxCumulativeBalanceMinor < 0;
    }

    public Money getDefaultDailyLimitMoney() {
        return Money.ofKobo(defaultDailyLimitMinor);
    }

    public static KycTier fromLevel(int level) {
        for (KycTier tier : values()) {
            if (tier.tierLevel == level) {
                return tier;
            }
        }
        return TIER_1;
    }
}
