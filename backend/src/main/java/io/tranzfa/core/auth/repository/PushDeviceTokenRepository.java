package io.tranzfa.core.auth.repository;

import io.tranzfa.core.auth.model.entity.PushDeviceToken;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface PushDeviceTokenRepository extends JpaRepository<PushDeviceToken, Long> {
    Optional<PushDeviceToken> findByToken(String token);
    java.util.List<PushDeviceToken> findAllByIdentity_Id(Long identityId);
    void deleteByIdentity_IdAndToken(Long identityId, String token);
}
