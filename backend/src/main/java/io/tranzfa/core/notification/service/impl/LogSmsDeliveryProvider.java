package io.tranzfa.core.notification.service.impl;

import io.tranzfa.core.notification.service.SmsDeliveryProvider;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Service;

@Slf4j
@Service
@Profile("local")
@ConditionalOnProperty(name = "app.sms.provider", havingValue = "log")
public class LogSmsDeliveryProvider implements SmsDeliveryProvider {

    @Override
    public void sendSms(String recipientPhone, String message) {
        log.info("[LOCAL-SMS] Dispatched security SMS notification (message redacted).");
    }
}
