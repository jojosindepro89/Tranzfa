package io.tranzfa.core.auth.service;

public record CustomerNotificationCreatedEvent(
        Long identityId,
        Long notificationId,
        String title,
        String body,
        String type) {
}
