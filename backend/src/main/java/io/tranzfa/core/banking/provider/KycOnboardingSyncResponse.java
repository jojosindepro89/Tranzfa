package io.tranzfa.core.banking.provider;

import lombok.Builder;

@Builder
public record KycOnboardingSyncResponse(
        String externalCustomerId,
        String status,
        int approvedTier,
        String verificationReference,
        String message
) {}
