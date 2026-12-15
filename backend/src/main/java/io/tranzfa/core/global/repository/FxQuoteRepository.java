package io.tranzfa.core.global.repository;

import io.tranzfa.core.global.model.entity.FxQuote;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Optional;

@Repository
public interface FxQuoteRepository extends JpaRepository<FxQuote, Long> {
    Optional<FxQuote> findByQuoteIdAndCustomerId(String quoteId, Long customerId);
}
