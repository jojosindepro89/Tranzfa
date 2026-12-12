package io.tranzfa.core.auth.repository;

import io.tranzfa.core.auth.model.entity.CustomerNotification;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;

public interface CustomerNotificationRepository extends JpaRepository<CustomerNotification, Long> {
    List<CustomerNotification> findTop100ByIdentity_IdOrderByCreatedOnDesc(Long identityId);
    Optional<CustomerNotification> findByIdAndIdentity_Id(Long id, Long identityId);

    @Modifying
    @Query("update CustomerNotification n set n.readAt = CURRENT_TIMESTAMP where n.identity.id = :identityId and n.readAt is null")
    int markAllReadByIdentity(@Param("identityId") Long identityId);
}
