package io.tranzfa.core.banking.provider;

import lombok.Builder;

@Builder
public record ProviderCardIssueResponse(
        String externalCardId,
        String maskedPan,
        int expiryMonth,
        int expiryYear,
        String status
) {}
