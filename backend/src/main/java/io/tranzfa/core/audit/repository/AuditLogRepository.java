package io.tranzfa.core.audit.repository;

import io.tranzfa.core.audit.model.entity.AuditLog;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface AuditLogRepository extends JpaRepository<AuditLog, Long> {

    List<AuditLog> findTop50ByIdentityIdOrderByCreatedOnDesc(Long identityId);
}
