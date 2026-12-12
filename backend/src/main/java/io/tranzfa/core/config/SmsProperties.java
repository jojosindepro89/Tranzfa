package io.tranzfa.core.config;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

@ConfigurationProperties(prefix = "app.sms")
public record SmsProperties(
        @DefaultValue("none") String provider,
        @DefaultValue("https://v3.api.termii.com") String baseUrl,
        @DefaultValue("") String apiKey,
        @DefaultValue("Tranzfa") String senderId,
        @DefaultValue("dnd") String channel) {
}
