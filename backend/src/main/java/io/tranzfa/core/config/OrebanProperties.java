package io.tranzfa.core.config;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

@ConfigurationProperties(prefix = "app.oreban")
public record OrebanProperties(
        @DefaultValue("") String baseUrl,
        @DefaultValue("") String apiKey,
        @DefaultValue("") String clientId,
        @DefaultValue("") String clientSecret,
        @DefaultValue("") String webhookSecret,
        @DefaultValue("090999") String defaultBankCode,
        @DefaultValue("Tranzfa Digital Bank") String defaultBankName,
        @DefaultValue("/api/v1/customers/accounts") String createAccountPath,
        @DefaultValue("/api/v1/transfers/name-enquiry") String nameEnquiryPath,
        @DefaultValue("/api/v1/transfers") String transferPath,
        @DefaultValue("/api/v1/transfers/{reference}") String transferStatusPath,
        @DefaultValue("/api/v1/kyc/verify") String kycSyncPath,
        @DefaultValue("/api/v1/cards") String cardIssuePath,
        @DefaultValue("10") int connectTimeoutSeconds,
        @DefaultValue("25") int readTimeoutSeconds) {
}
