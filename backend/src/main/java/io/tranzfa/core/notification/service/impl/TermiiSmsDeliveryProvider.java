package io.tranzfa.core.notification.service.impl;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import io.tranzfa.core.config.SmsProperties;
import io.tranzfa.core.notification.service.SmsDeliveryProvider;
import lombok.extern.slf4j.Slf4j;
import org.apache.commons.lang3.StringUtils;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatusCode;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestClient;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Slf4j
@Service
@ConditionalOnProperty(name = "app.sms.provider", havingValue = "termii")
public class TermiiSmsDeliveryProvider implements SmsDeliveryProvider {

    private final SmsProperties smsProperties;
    private final RestClient termiiSmsRestClient;
    private final ObjectMapper objectMapper = new ObjectMapper();

    public TermiiSmsDeliveryProvider(
            SmsProperties smsProperties,
            @Qualifier("termiiSmsRestClient") RestClient termiiSmsRestClient) {
        this.smsProperties = smsProperties;
        this.termiiSmsRestClient = termiiSmsRestClient;
    }

    @Override
    public void sendSms(String recipientPhone, String message) {
        String apiKey = requireApiKey();
        String normalizedPhone = requireNormalizedPhone(recipientPhone);
        String channel = StringUtils.defaultIfBlank(smsProperties.channel(), "dnd").trim();

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("to", normalizedPhone);
        payload.put("from", StringUtils.defaultIfBlank(smsProperties.senderId(), "Tranzfa").trim());
        payload.put("sms", message);
        payload.put("type", "plain");
        payload.put("channel", channel);
        payload.put("api_key", apiKey);

        postTermiiJson(
                "/api/sms/send",
                payload,
                "SMS delivery failed upstream",
                "SMS dispatched via Termii (" + channel + " channel).");
    }

    @Override
    public void sendWhatsAppOtp(String recipientPhone, String otpCode, String fallbackMessage) {
        String apiKey = requireApiKey();
        String normalizedPhone = requireNormalizedPhone(recipientPhone);

        if (StringUtils.isNotBlank(smsProperties.whatsappDeviceId())
                && StringUtils.isNotBlank(smsProperties.whatsappTemplateId())) {
            Map<String, Object> payload = new LinkedHashMap<>();
            payload.put("api_key", apiKey);
            payload.put("phone_number", normalizedPhone);
            payload.put("device_id", smsProperties.whatsappDeviceId().trim());
            payload.put("template_id", smsProperties.whatsappTemplateId().trim());
            payload.put("data", Map.of("otp", otpCode));
            postTermiiJson(
                    "/api/send/template",
                    payload,
                    "WhatsApp OTP delivery failed upstream",
                    "WhatsApp template OTP dispatched via Termii.");
            return;
        }

        String channel = StringUtils.defaultIfBlank(smsProperties.whatsappChannel(), "whatsapp_otp").trim();
        String from = StringUtils.firstNonBlank(smsProperties.whatsappSenderId(), smsProperties.senderId(), "Tranzfa").trim();

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("to", normalizedPhone);
        payload.put("from", from);
        payload.put("sms", "whatsapp_otp".equalsIgnoreCase(channel) ? otpCode : fallbackMessage);
        payload.put("type", "plain");
        payload.put("channel", channel);
        payload.put("api_key", apiKey);

        postTermiiJson(
                "/api/sms/send",
                payload,
                "WhatsApp OTP delivery failed upstream",
                "WhatsApp OTP dispatched via Termii (" + channel + " channel).");
    }

    @Override
    public void sendVoiceOtp(String recipientPhone, String otpCode, String fallbackMessage) {
        String apiKey = requireApiKey();
        String normalizedPhone = requireNormalizedPhone(recipientPhone);
        String digitsOnly = otpCode == null ? "" : otpCode.replaceAll("[^0-9]", "");
        if (digitsOnly.length() < 4 || digitsOnly.length() > 8) {
            throw new IllegalArgumentException("Voice OTP code must be 4 to 8 digits.");
        }

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("api_key", apiKey);
        payload.put("phone_number", normalizedPhone);
        payload.put("code", Integer.parseInt(digitsOnly));

        postTermiiJson(
                "/api/sms/otp/call",
                payload,
                "Voice OTP call failed upstream",
                "Voice OTP call dispatched via Termii.");
    }

    @Override
    public void sendWhatsAppNotification(String recipientPhone, String title, String body) {
        if (!smsProperties.whatsappEnabled() || StringUtils.isBlank(smsProperties.apiKey())) {
            return;
        }
        String normalizedPhone = normalizeNigerianMsisdn(recipientPhone);
        if (StringUtils.isBlank(normalizedPhone)) {
            return;
        }

        if (StringUtils.isNotBlank(smsProperties.whatsappDeviceId())
                && StringUtils.isNotBlank(smsProperties.whatsappTemplateId())) {
            Map<String, Object> payload = new LinkedHashMap<>();
            payload.put("api_key", smsProperties.apiKey().trim());
            payload.put("phone_number", normalizedPhone);
            payload.put("device_id", smsProperties.whatsappDeviceId().trim());
            payload.put("template_id", smsProperties.whatsappTemplateId().trim());
            payload.put("data", Map.of(
                    "title", StringUtils.defaultIfBlank(title, "Tranzfa Alert"),
                    "message", StringUtils.defaultIfBlank(body, "Account notification")));
            postTermiiJson(
                    "/api/send/template",
                    payload,
                    "WhatsApp notification failed upstream",
                    "WhatsApp notification dispatched via Termii.");
            return;
        }

        if (StringUtils.isBlank(smsProperties.whatsappSenderId())) {
            log.info("Skipping Termii WhatsApp notification until TERMII_WHATSAPP_DEVICE_ID/TEMPLATE_ID or TERMII_WHATSAPP_SENDER_ID is configured.");
            return;
        }

        String channel = StringUtils.defaultIfBlank(smsProperties.whatsappChannel(), "whatsapp").trim();
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("to", normalizedPhone);
        payload.put("from", smsProperties.whatsappSenderId().trim());
        payload.put("sms", "Tranzfa - " + StringUtils.defaultIfBlank(title, "Alert") + ": " + StringUtils.trimToEmpty(body));
        payload.put("type", "plain");
        payload.put("channel", channel);
        payload.put("api_key", smsProperties.apiKey().trim());

        postTermiiJson(
                "/api/sms/send",
                payload,
                "WhatsApp notification failed upstream",
                "WhatsApp notification dispatched via Termii (" + channel + " channel).");
    }

    @Override
    public void sendEmailOtp(String recipientEmail, String otpCode) {
        String apiKey = requireApiKey();
        if (StringUtils.isBlank(recipientEmail) || !recipientEmail.contains("@")) {
            throw new IllegalArgumentException("Valid recipient email address is required for Email OTP.");
        }
        if (StringUtils.isBlank(smsProperties.emailConfigId())) {
            throw new IllegalStateException("TERMII_EMAIL_CONFIG_ID must be configured for Termii Email OTP.");
        }

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("api_key", apiKey);
        payload.put("email_address", recipientEmail.trim());
        payload.put("code", otpCode);
        payload.put("email_configuration_id", smsProperties.emailConfigId().trim());

        postTermiiJson(
                "/api/email/otp/send",
                payload,
                "Email OTP delivery failed upstream",
                "Email OTP dispatched via Termii.");
    }

    @Override
    public void sendEmailNotification(String recipientEmail, String subject, String body, String customerName) {
        if (!smsProperties.emailEnabled()
                || StringUtils.isBlank(smsProperties.apiKey())
                || StringUtils.isBlank(smsProperties.emailConfigId())
                || StringUtils.isBlank(smsProperties.emailTemplateId())
                || StringUtils.isBlank(recipientEmail)
                || !recipientEmail.contains("@")) {
            return;
        }

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("api_key", smsProperties.apiKey().trim());
        payload.put("email", recipientEmail.trim());
        payload.put("subject", StringUtils.defaultIfBlank(subject, "Tranzfa Notification"));
        payload.put("email_configuration_id", smsProperties.emailConfigId().trim());
        payload.put("template_id", smsProperties.emailTemplateId().trim());
        payload.put("variables", Map.of(
                "title", StringUtils.defaultIfBlank(subject, "Tranzfa Notification"),
                "message", StringUtils.defaultIfBlank(body, "Your Tranzfa account has an update."),
                "customer_name", StringUtils.defaultIfBlank(customerName, "Customer"),
                "app_name", "Tranzfa"));

        postTermiiJson(
                "/api/templates/send-email",
                payload,
                "Email notification failed upstream",
                "Email notification dispatched via Termii.");
    }

    private String requireApiKey() {
        if (StringUtils.isBlank(smsProperties.apiKey())) {
            throw new IllegalStateException("TERMII_API_KEY must be configured when app.sms.provider=termii.");
        }
        return smsProperties.apiKey().trim();
    }

    private String requireNormalizedPhone(String recipientPhone) {
        String normalizedPhone = normalizeNigerianMsisdn(recipientPhone);
        if (StringUtils.isBlank(normalizedPhone)) {
            throw new IllegalArgumentException("Recipient phone number is required for Termii delivery.");
        }
        return normalizedPhone;
    }

    private void postTermiiJson(
            String uri,
            Map<String, Object> payload,
            String failurePrefix,
            String successLog) {
        termiiSmsRestClient.post()
                .uri(uri)
                .contentType(MediaType.APPLICATION_JSON)
                .body(payload)
                .retrieve()
                .onStatus(HttpStatusCode::isError, (req, resp) -> {
                    String safeReason = extractSafeErrorReason(resp.getBody().readAllBytes());
                    log.error("Termii gateway rejected delivery (uri={}, status={}, reason={})",
                            uri, resp.getStatusCode(), safeReason);
                    if (safeReason.contains("SENDER_ID_NOT_APPROVED")) {
                        String activeSender = StringUtils.defaultIfBlank(smsProperties.senderId(), "Tranzfa");
                        throw new IllegalStateException(
                                "Sender ID '" + activeSender + "' is not approved on your Termii account yet "
                                        + "(SENDER_ID_NOT_APPROVED). Approve it at accounts.termii.com or try Voice Call.");
                    }
                    throw new IllegalStateException(failurePrefix + ": " + safeReason);
                })
                .toBodilessEntity();

        log.info(successLog);
    }

    private String extractSafeErrorReason(byte[] rawBody) {
        if (rawBody == null || rawBody.length == 0) {
            return "upstream error";
        }
        String text = new String(rawBody, StandardCharsets.UTF_8);
        try {
            JsonNode node = objectMapper.readTree(text);
            if (node != null) {
                if (node.has("validationErrors") && node.get("validationErrors").isObject()) {
                    List<String> msgs = new ArrayList<>();
                    node.get("validationErrors").properties().forEach(entry -> {
                        if (entry.getValue() != null && !entry.getValue().asText().isBlank()) {
                            msgs.add(entry.getValue().asText());
                        }
                    });
                    if (!msgs.isEmpty()) {
                        return StringUtils.abbreviate(String.join("; ", msgs), 160);
                    }
                }
                if (node.hasNonNull("message")) {
                    return StringUtils.abbreviate(node.get("message").asText(), 160);
                }
            }
        } catch (Exception ignored) {
            // Fall back to sanitized snippet below.
        }
        return StringUtils.abbreviate(text.replaceAll("\\s+", " ").trim(), 160);
    }

    private String normalizeNigerianMsisdn(String rawPhone) {
        String digits = rawPhone == null ? "" : rawPhone.replaceAll("[^0-9]", "");
        if (digits.startsWith("0") && digits.length() == 11) {
            return "234" + digits.substring(1);
        }
        if (digits.length() == 10 && !digits.startsWith("234")) {
            return "234" + digits;
        }
        return digits;
    }
}
