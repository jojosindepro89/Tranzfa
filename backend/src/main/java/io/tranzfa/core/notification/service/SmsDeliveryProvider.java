package io.tranzfa.core.notification.service;

public interface SmsDeliveryProvider {

    void sendSms(String recipientPhone, String message);
}
