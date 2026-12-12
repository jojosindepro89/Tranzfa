package io.tranzfa.core.notification.service.impl;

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

import java.util.LinkedHashMap;
import java.util.Map;

@Slf4j
@Service
@ConditionalOnProperty(name = "app.sms.provider", havingValue = "termii")
public class TermiiSmsDeliveryProvider implements SmsDeliveryProvider {

    private final SmsProperties smsProperties;
    private final RestClient termiiSmsRestClient;

    public TermiiSmsDeliveryProvider(
            SmsProperties smsProperties,
            @Qualifier("termiiSmsRestClient") RestClient termiiSmsRestClient) {
        this.smsProperties = smsProperties;
        this.termiiSmsRestClient = termiiSmsRestClient;
    }

    @Override
    public void sendSms(String recipientPhone, String message) {
        if (StringUtils.isBlank(smsProperties.apiKey())) {
            throw new IllegalStateException("TERMII_API_KEY must be configured when app.sms.provider=termii.");
        }
        String normalizedPhone = normalizeNigerianMsisdn(recipientPhone);
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("to", normalizedPhone);
        payload.put("from", StringUtils.defaultIfBlank(smsProperties.senderId(), "Tranzfa"));
        payload.put("sms", message);
        payload.put("type", "plain");
        payload.put("channel", StringUtils.defaultIfBlank(smsProperties.channel(), "dnd"));
        payload.put("api_key", smsProperties.apiKey().trim());

        termiiSmsRestClient.post()
                .uri("/api/sms/send")
                .contentType(MediaType.APPLICATION_JSON)
                .body(payload)
                .retrieve()
                .onStatus(HttpStatusCode::isError, (req, resp) -> {
                    resp.getBody().readAllBytes();
                    log.error("Termii SMS gateway rejected delivery with status {}", resp.getStatusCode());
                    throw new IllegalStateException("SMS delivery failed upstream.");
                })
                .toBodilessEntity();

        log.info("OTP SMS dispatched via Termii DND channel.");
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
