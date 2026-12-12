package io.tranzfa.core.vtu.repository;

import io.tranzfa.core.vtu.model.entity.BillPayment;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface BillPaymentRepository extends JpaRepository<BillPayment, Long> {

    List<BillPayment> findTop50ByCustomerIdOrderByCreatedOnDesc(Long customerId);
}
