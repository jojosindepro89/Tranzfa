package io.tranzfa.core.audit.service;

import io.tranzfa.core.audit.model.entity.AuditLog;
import io.tranzfa.core.audit.repository.AuditLogRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class AuditService {

    private final AuditLogRepository auditLogRepository;

    @Transactional
    public void record(Long identityId, String action, String resourceType, String resourceId, String details) {
        auditLogRepository.save(AuditLog.builder()
                .identityId(identityId)
                .action(action)
                .resourceType(resourceType)
                .resourceId(resourceId)
                .details(details)
                .build());
    }
}
