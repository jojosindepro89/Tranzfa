package io.tranzfa.core.config;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

@ConfigurationProperties(prefix = "app.global")
public record GlobalProperties(
        @DefaultValue("tranzfa-ledger") String provider,
        @DefaultValue("") String custodyBaseUrl,
        @DefaultValue("") String custodyApiKey,
        @DefaultValue("2.50") double wireFeeUsd,
        @DefaultValue("0.10") double onchainFeeUsd) {
}
