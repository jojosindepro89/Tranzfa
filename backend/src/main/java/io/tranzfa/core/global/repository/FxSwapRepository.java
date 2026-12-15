package io.tranzfa.core.global.repository;

import io.tranzfa.core.global.model.entity.FxSwap;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface FxSwapRepository extends JpaRepository<FxSwap, Long> {
    List<FxSwap> findAllByCustomerIdOrderByCreatedOnDesc(Long customerId);
}
