package io.tranzfa.core.auth.service;

import io.tranzfa.core.auth.dto.CustomerNotificationResponse;
import io.tranzfa.core.auth.model.entity.CustomerNotification;
import io.tranzfa.core.auth.model.entity.Identity;
import io.tranzfa.core.common.exception.ResourceNotFoundException;
import io.tranzfa.core.auth.repository.CustomerNotificationRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;

@Service
@RequiredArgsConstructor
public class CustomerNotificationService {
    private final CustomerNotificationRepository notifications;
    private final ApplicationEventPublisher events;

    @Transactional
    public CustomerNotificationResponse publish(Identity identity, String title, String body, String type) {
        CustomerNotification saved = notifications.save(CustomerNotification.builder()
                .identity(identity)
                .title(title)
                .body(body)
                .type(type)
                .build());
        events.publishEvent(new CustomerNotificationCreatedEvent(identity.getId(), saved.getId(), title, body, type));
        return CustomerNotificationResponse.from(saved);
    }

    @Transactional(readOnly = true)
    public List<CustomerNotificationResponse> list(Long identityId) {
        return notifications.findTop100ByIdentity_IdOrderByCreatedOnDesc(identityId).stream()
                .map(CustomerNotificationResponse::from).toList();
    }

    @Transactional
    public void markRead(Long identityId, Long notificationId) {
        CustomerNotification notification = notifications.findByIdAndIdentity_Id(notificationId, identityId)
                .orElseThrow(() -> new ResourceNotFoundException("Notification not found."));
        if (notification.getReadAt() == null) notification.setReadAt(Instant.now());
    }

    @Transactional
    public void markAllRead(Long identityId) {
        notifications.markAllReadByIdentity(identityId);
    }

}
