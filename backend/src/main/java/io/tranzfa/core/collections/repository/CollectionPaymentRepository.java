package io.tranzfa.core.collections.repository;

import io.tranzfa.core.collections.model.entity.CollectionPayment;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface CollectionPaymentRepository extends JpaRepository<CollectionPayment, Long> {
    List<CollectionPayment> findAllByCustomerIdOrderByCreatedOnDesc(Long customerId);
}
