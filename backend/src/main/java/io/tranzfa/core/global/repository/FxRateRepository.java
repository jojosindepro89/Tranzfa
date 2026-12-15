package io.tranzfa.core.global.repository;

import io.tranzfa.core.global.model.entity.FxRate;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface FxRateRepository extends JpaRepository<FxRate, Long> {
    Optional<FxRate> findByPairIgnoreCaseAndIsActiveTrue(String pair);
    List<FxRate> findAllByIsActiveTrueOrderByPairAsc();
}
