package io.tranzfa.core.auth.service;

import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.FirebaseMessagingException;
import com.google.firebase.messaging.Message;
import com.google.firebase.messaging.MessagingErrorCode;
import com.google.firebase.messaging.Notification;
import io.tranzfa.core.auth.repository.PushDeviceTokenRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

@Slf4j
@Component
@RequiredArgsConstructor
public class CustomerNotificationPushListener {
    private final PushDeviceTokenRepository devices;
    private final ObjectProvider<FirebaseMessaging> firebaseMessaging;

    @Async
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void deliver(CustomerNotificationCreatedEvent event) {
        FirebaseMessaging messaging = firebaseMessaging.getIfAvailable();
        if (messaging == null) {
            log.info("Push delivery is disabled; notification {} remains available in the inbox", event.notificationId());
            return;
        }
        for (var device : devices.findAllByIdentity_Id(event.identityId())) {
            Message message = Message.builder()
                    .setToken(device.getToken())
                    // Push content is intentionally generic. Never include balance, account number, OTP, or PIN.
                    .setNotification(Notification.builder().setTitle(event.title()).setBody(event.body()).build())
                    .putData("type", event.type())
                    .putData("notificationId", event.notificationId().toString())
                    .build();
            try {
                messaging.send(message);
            } catch (FirebaseMessagingException exception) {
                if (exception.getMessagingErrorCode() == MessagingErrorCode.UNREGISTERED) {
                    devices.delete(device);
                    log.info("Removed an expired push token for identity {}", event.identityId());
                } else {
                    log.warn("Push delivery failed for identity {} with code {}", event.identityId(), exception.getMessagingErrorCode());
                }
            }
        }
    }
}
