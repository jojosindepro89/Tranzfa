package io.tranzfa.core.banking.provider;

import lombok.Builder;

@Builder
public record ProviderCardIssueRequest(
        Long customerId,
        String externalCustomerId,
        String externalAccountId,
        String accountNumber,
        String cardBrand,
        String cardType,
        String cardholderName,
        long dailyLimitMinor,
        String currency
) {}
