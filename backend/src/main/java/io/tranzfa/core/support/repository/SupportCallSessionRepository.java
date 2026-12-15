package io.tranzfa.core.support.repository;

import io.tranzfa.core.support.model.entity.SupportCallSession;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface SupportCallSessionRepository extends JpaRepository<SupportCallSession, Long> {
    Optional<SupportCallSession> findByCallReferenceAndCustomerId(String callReference, Long customerId);
    List<SupportCallSession> findAllByCustomerIdOrderByCreatedOnDesc(Long customerId);
}
