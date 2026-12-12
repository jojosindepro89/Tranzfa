package io.tranzfa.core.banking.provider;

import lombok.Builder;

@Builder
public record NameEnquiryResponse(
        String bankCode,
        String bankName,
        String accountNumber,
        String accountName,
        String bvnMasked,
        String kycLevel,
        String sessionId
) {}
