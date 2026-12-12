package io.tranzfa.core.banking.provider;

import lombok.Builder;

@Builder
public record ProviderTransferResponse(
        String status,
        String externalReference,
        String sessionId,
        long feeMinor,
        String responseCode,
        String message,
        String rawPayload
) {}
