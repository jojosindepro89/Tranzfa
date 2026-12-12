package io.tranzfa.core.notification.service;

import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.repository.CustomerRepository;
import io.tranzfa.core.auth.service.CustomerNotificationCreatedEvent;
import io.tranzfa.core.config.SmsProperties;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.beans.factory.ObjectProvider;

import java.util.Optional;
import java.util.Set;

import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.contains;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class CustomerNotificationSmsListenerTest {

    @Mock private CustomerRepository customerRepository;
    @Mock private SmsDeliveryProvider smsDeliveryProvider;
    @Mock private ObjectProvider<SmsDeliveryProvider> smsProviderWrapper;

    @Test
    @DisplayName("Should dispatch SMS alert via Termii when notificationsEnabled=true and type matches")
    void shouldDeliverSmsAlertForTransactionNotification() {
        SmsProperties props = SmsProperties.forSms(
                "termii", "https://v3.api.termii.com", "tlv_test", "N-Alert", "generic",
                true, Set.of("transaction", "security", "account"));
        CustomerNotificationSmsListener listener = new CustomerNotificationSmsListener(
                props, customerRepository, smsProviderWrapper);

        Customer customer = Customer.builder()
                .phone("+2348031234567")
                .firstName("Joseph")
                .lastName("Bassey")
                .email("jbassey96@gmail.com")
                .build();
        when(smsProviderWrapper.getIfAvailable()).thenReturn(smsDeliveryProvider);
        when(customerRepository.findByIdentityId(3L)).thenReturn(Optional.of(customer));

        listener.deliver(new CustomerNotificationCreatedEvent(
                3L, 11L, "Transfer Successful", "Your transfer request (TZF-101) has been submitted.", "transaction"));

        verify(smsDeliveryProvider).sendSms(
                eq("+2348031234567"),
                contains("Tranzfa - Transfer Successful: Your transfer request (TZF-101) has been submitted."));
    }

    @Test
    @DisplayName("Should skip SMS delivery when notificationsEnabled=false")
    void shouldSkipWhenNotificationsDisabled() {
        SmsProperties props = SmsProperties.forSms(
                "termii", "https://v3.api.termii.com", "tlv_test", "N-Alert", "generic",
                false, Set.of("transaction", "security", "account"));
        CustomerNotificationSmsListener listener = new CustomerNotificationSmsListener(
                props, customerRepository, smsProviderWrapper);

        listener.deliver(new CustomerNotificationCreatedEvent(
                3L, 12L, "Transfer Successful", "Done", "transaction"));

        verify(smsDeliveryProvider, never()).sendSms(anyString(), anyString());
        verify(customerRepository, never()).findByIdentityId(3L);
    }

    @Test
    @DisplayName("Should swallow upstream Termii errors gracefully inside async listener")
    void shouldHandleUpstreamSmsFailuresWithoutThrowing() {
        SmsProperties props = SmsProperties.forSms(
                "termii", "https://v3.api.termii.com", "tlv_test", "N-Alert", "generic",
                true, Set.of("security"));
        CustomerNotificationSmsListener listener = new CustomerNotificationSmsListener(
                props, customerRepository, smsProviderWrapper);

        Customer customer = Customer.builder().phone("08031234567").build();
        when(smsProviderWrapper.getIfAvailable()).thenReturn(smsDeliveryProvider);
        when(customerRepository.findByIdentityId(3L)).thenReturn(Optional.of(customer));
        doThrow(new IllegalStateException("SMS delivery failed upstream."))
                .when(smsDeliveryProvider).sendSms(anyString(), anyString());

        listener.deliver(new CustomerNotificationCreatedEvent(
                3L, 13L, "Password Changed", "Your Tranzfa sign-in password was updated.", "security"));

        verify(smsDeliveryProvider).sendSms(eq("08031234567"), contains("Password Changed"));
    }
}
