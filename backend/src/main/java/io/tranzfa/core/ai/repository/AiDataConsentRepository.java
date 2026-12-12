package io.tranzfa.core.ai.repository;

import io.tranzfa.core.ai.model.entity.AiDataConsent;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface AiDataConsentRepository extends JpaRepository<AiDataConsent, Long> {
    Optional<AiDataConsent> findByIdentity_Id(Long identityId);
}
