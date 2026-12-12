package io.tranzfa.core.banking.provider;

import lombok.Builder;

@Builder
public record KycOnboardingSyncRequest(
        Long customerId,
        String phone,
        String email,
        String firstName,
        String middleName,
        String lastName,
        String dateOfBirth,
        String bvnOrNin,
        int requestedTier,
        String documentType,
        String documentUrl
) {}
