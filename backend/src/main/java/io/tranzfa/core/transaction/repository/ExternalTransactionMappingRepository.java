package io.tranzfa.core.transaction.repository;

import io.tranzfa.core.transaction.model.entity.ExternalTransactionMapping;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Optional;

@Repository
public interface ExternalTransactionMappingRepository extends JpaRepository<ExternalTransactionMapping, Long> {

    Optional<ExternalTransactionMapping> findByTransactionId(Long transactionId);

    Optional<ExternalTransactionMapping> findByProviderAndExternalReference(String provider, String externalReference);
}
