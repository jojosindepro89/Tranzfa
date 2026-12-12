package io.tranzfa.core.config;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

@ConfigurationProperties(prefix = "app.vtu.pairgate")
public record PairgateProperties(
        @DefaultValue("https://pairgate.com/api/v1") String baseUrl,
        @DefaultValue("") String apiKey,
        @DefaultValue("false") boolean testMode) {
}
