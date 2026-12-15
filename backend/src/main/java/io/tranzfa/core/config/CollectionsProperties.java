package io.tranzfa.core.config;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

@ConfigurationProperties(prefix = "app.collections")
public record CollectionsProperties(
        @DefaultValue("remita") String provider,
        @DefaultValue("") String baseUrl,
        @DefaultValue("") String merchantId,
        @DefaultValue("") String apiKey,
        @DefaultValue("100.0") double feeNgn) {
}
