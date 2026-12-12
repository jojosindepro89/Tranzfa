package io.tranzfa.core.notification.service;

public interface SmsDeliveryProvider {

    void sendSms(String recipientPhone, String message);

    default void sendWhatsAppOtp(String recipientPhone, String otpCode, String fallbackMessage) {
        sendSms(recipientPhone, fallbackMessage);
    }

    default void sendVoiceOtp(String recipientPhone, String otpCode, String fallbackMessage) {
        sendSms(recipientPhone, fallbackMessage);
    }

    default void sendWhatsAppNotification(String recipientPhone, String title, String body) {
        // Channel-specific implementations may override for WhatsApp alerts.
    }

    default void sendEmailOtp(String recipientEmail, String otpCode) {
        throw new IllegalStateException("Email OTP delivery is not configured for the active messaging provider.");
    }

    default void sendEmailNotification(String recipientEmail, String subject, String body, String customerName) {
        // Channel-specific implementations may override for email notifications.
    }
}
