package io.tranzfa.core.config;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

@ConfigurationProperties(prefix = "app.vtu")
public record VtuProperties(
        @DefaultValue("vtung") String provider,
        @DefaultValue("https://sandbox.vtu.ng/v1") String baseUrl,
        @DefaultValue("") String secretKey,
        @DefaultValue("") String publicKey) {
}
