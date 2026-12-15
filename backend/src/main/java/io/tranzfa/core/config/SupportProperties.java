package io.tranzfa.core.config;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

@ConfigurationProperties(prefix = "app.support")
public record SupportProperties(
        @DefaultValue("support@tranzfa.ng") String email,
        @DefaultValue("+234 700 872 6932") String hotline,
        @DefaultValue("") String webhookUrl,
        @DefaultValue("tranzfa-rtc") String voipProvider) {
}
