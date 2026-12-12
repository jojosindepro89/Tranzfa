package io.tranzfa.core.config;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

import java.util.Set;

@ConfigurationProperties(prefix = "app.sms")
public record SmsProperties(
        @DefaultValue("none") String provider,
        @DefaultValue("https://v3.api.termii.com") String baseUrl,
        @DefaultValue("") String apiKey,
        @DefaultValue("Tranzfa") String senderId,
        @DefaultValue("dnd") String channel,
        @DefaultValue("false") boolean notificationsEnabled,
        @DefaultValue({"transaction", "security", "account"}) Set<String> notificationTypes,
        @DefaultValue("false") boolean whatsappEnabled,
        @DefaultValue("whatsapp_otp") String whatsappChannel,
        @DefaultValue("") String whatsappSenderId,
        @DefaultValue("") String whatsappDeviceId,
        @DefaultValue("") String whatsappTemplateId,
        @DefaultValue("false") boolean emailEnabled,
        @DefaultValue("") String emailConfigId,
        @DefaultValue("") String emailTemplateId) {

    public static SmsProperties forSms(
            String provider,
            String baseUrl,
            String apiKey,
            String senderId,
            String channel,
            boolean notificationsEnabled,
            Set<String> notificationTypes) {
        return new SmsProperties(
                provider,
                baseUrl,
                apiKey,
                senderId,
                channel,
                notificationsEnabled,
                notificationTypes,
                false,
                "whatsapp_otp",
                "",
                "",
                "",
                false,
                "",
                "");
    }
}
