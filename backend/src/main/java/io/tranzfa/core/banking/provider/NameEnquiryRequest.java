package io.tranzfa.core.banking.provider;

import lombok.Builder;

@Builder
public record NameEnquiryRequest(
        String bankCode,
        String accountNumber
) {}
