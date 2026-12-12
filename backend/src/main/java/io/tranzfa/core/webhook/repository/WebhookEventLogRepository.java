package io.tranzfa.core.webhook.repository;

import io.tranzfa.core.webhook.model.entity.WebhookEventLog;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Optional;

@Repository
public interface WebhookEventLogRepository extends JpaRepository<WebhookEventLog, Long> {

    Optional<WebhookEventLog> findByProviderAndEventId(String provider, String eventId);
}
