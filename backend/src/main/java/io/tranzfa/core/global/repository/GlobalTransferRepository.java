package io.tranzfa.core.global.repository;

import io.tranzfa.core.global.model.entity.GlobalTransfer;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface GlobalTransferRepository extends JpaRepository<GlobalTransfer, Long> {
    List<GlobalTransfer> findAllByCustomerIdOrderByCreatedOnDesc(Long customerId);
}
