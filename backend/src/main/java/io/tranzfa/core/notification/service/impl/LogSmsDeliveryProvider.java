package io.tranzfa.core.notification.service.impl;

import io.tranzfa.core.notification.service.SmsDeliveryProvider;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Service;

@Slf4j
@Service
@Profile({"local", "neon"})
@ConditionalOnProperty(name = "app.sms.provider", havingValue = "log")
public class LogSmsDeliveryProvider implements SmsDeliveryProvider {

    @Override
    public void sendSms(String recipientPhone, String message) {
        log.info("[LOCAL-SMS] Dispatched security SMS notification (message redacted).");
    }

    @Override
    public void sendWhatsAppOtp(String recipientPhone, String otpCode, String fallbackMessage) {
        log.info("[LOCAL-WHATSAPP] Dispatched WhatsApp OTP notification (code redacted).");
    }

    @Override
    public void sendVoiceOtp(String recipientPhone, String otpCode, String fallbackMessage) {
        log.info("[LOCAL-VOICE] Dispatched Voice OTP call notification (code redacted).");
    }

    @Override
    public void sendWhatsAppNotification(String recipientPhone, String title, String body) {
        log.info("[LOCAL-WHATSAPP] Dispatched WhatsApp notification (title={}).", title);
    }

    @Override
    public void sendEmailOtp(String recipientEmail, String otpCode) {
        log.info("[LOCAL-EMAIL] Dispatched Email OTP notification (code redacted).");
    }

    @Override
    public void sendEmailNotification(String recipientEmail, String subject, String body, String customerName) {
        log.info("[LOCAL-EMAIL] Dispatched Email notification (subject={}).", subject);
    }
}
