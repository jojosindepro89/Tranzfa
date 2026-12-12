package io.tranzfa.core.notification.service;

import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.repository.CustomerRepository;
import io.tranzfa.core.auth.service.CustomerNotificationCreatedEvent;
import io.tranzfa.core.config.SmsProperties;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.apache.commons.lang3.StringUtils;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

import java.util.Locale;
import java.util.Set;

/**
 * Dispatches transactional and security SMS alerts via the configured {@link SmsDeliveryProvider}
 * (such as Termii) after the enclosing banking transaction commits.
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class CustomerNotificationSmsListener {

    private static final Set<String> DEFAULT_TYPES = Set.of("transaction", "security", "account");

    private final SmsProperties smsProperties;
    private final CustomerRepository customerRepository;
    private final ObjectProvider<SmsDeliveryProvider> smsDeliveryProvider;

    @Async
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void deliver(CustomerNotificationCreatedEvent event) {
        if (event == null
                || (!smsProperties.notificationsEnabled()
                    && !smsProperties.whatsappEnabled()
                    && !smsProperties.emailEnabled())) {
            return;
        }
        SmsDeliveryProvider provider = smsDeliveryProvider.getIfAvailable();
        if (provider == null || event.identityId() == null) {
            return;
        }
        if (!isTypeEnabled(event.type())) {
            return;
        }

        Customer customer = customerRepository.findByIdentityId(event.identityId()).orElse(null);
        if (customer == null) {
            return;
        }

        String smsText = formatNotificationSms(event.title(), event.body());
        if (smsProperties.notificationsEnabled()
                && StringUtils.isNotBlank(customer.getPhone())
                && StringUtils.isNotBlank(smsText)) {
            try {
                provider.sendSms(customer.getPhone().trim(), smsText);
            } catch (Exception ex) {
                log.warn("SMS notification delivery failed for notification {}: {}",
                        event.notificationId(), ex.getMessage());
            }
        }

        if (smsProperties.whatsappEnabled() && StringUtils.isNotBlank(customer.getPhone())) {
            try {
                provider.sendWhatsAppNotification(customer.getPhone().trim(), event.title(), event.body());
            } catch (Exception ex) {
                log.warn("WhatsApp notification delivery failed for notification {}: {}",
                        event.notificationId(), ex.getMessage());
            }
        }

        if (smsProperties.emailEnabled() && StringUtils.isNotBlank(customer.getEmail())) {
            try {
                String subject = StringUtils.isBlank(event.title())
                        ? "Tranzfa Account Alert"
                        : "Tranzfa - " + event.title().trim();
                provider.sendEmailNotification(
                        customer.getEmail().trim(),
                        subject,
                        event.body(),
                        customer.getFullName());
            } catch (Exception ex) {
                log.warn("Email notification delivery failed for notification {}: {}",
                        event.notificationId(), ex.getMessage());
            }
        }
    }

    private boolean isTypeEnabled(String type) {
        if (StringUtils.isBlank(type)) {
            return false;
        }
        Set<String> allowed = smsProperties.notificationTypes() != null && !smsProperties.notificationTypes().isEmpty()
                ? smsProperties.notificationTypes()
                : DEFAULT_TYPES;
        String normalized = type.trim().toLowerCase(Locale.ROOT);
        return allowed.stream().anyMatch(entry -> entry != null && entry.trim().toLowerCase(Locale.ROOT).equals(normalized));
    }

    private String formatNotificationSms(String title, String body) {
        String cleanTitle = StringUtils.trimToEmpty(title);
        String cleanBody = StringUtils.trimToEmpty(body);
        if (cleanTitle.isEmpty() && cleanBody.isEmpty()) {
            return "";
        }
        String raw = cleanTitle.isEmpty()
                ? "Tranzfa Alert: " + cleanBody
                : (cleanBody.isEmpty() ? "Tranzfa Alert: " + cleanTitle : "Tranzfa - " + cleanTitle + ": " + cleanBody);
        return StringUtils.abbreviate(raw.replaceAll("\\s+", " ").trim(), 300);
    }
}
