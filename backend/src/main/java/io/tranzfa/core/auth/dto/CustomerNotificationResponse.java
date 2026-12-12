package io.tranzfa.core.auth.dto;

import io.tranzfa.core.auth.model.entity.CustomerNotification;

import java.time.Instant;

public record CustomerNotificationResponse(
        Long id,
        String title,
        String body,
        String type,
        Instant createdAt,
        boolean isRead) {
    public static CustomerNotificationResponse from(CustomerNotification notification) {
        return new CustomerNotificationResponse(
                notification.getId(), notification.getTitle(), notification.getBody(), notification.getType(),
                notification.getCreatedOn(), notification.getReadAt() != null);
    }
}
