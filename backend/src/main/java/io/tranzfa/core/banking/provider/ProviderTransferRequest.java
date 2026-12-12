package io.tranzfa.core.banking.provider;

import lombok.Builder;

@Builder
public record ProviderTransferRequest(
        String idempotencyKey,
        String reference,
        String sourceAccountNumber,
        String sourceExternalAccountId,
        String destinationBankCode,
        String destinationAccountNumber,
        String destinationAccountName,
        long amountMinor,
        String currency,
        String narration
) {}
