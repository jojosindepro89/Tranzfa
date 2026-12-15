package io.tranzfa.core.support.repository;

import io.tranzfa.core.support.model.entity.SupportTicket;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface SupportTicketRepository extends JpaRepository<SupportTicket, Long> {
    List<SupportTicket> findAllByCustomerIdOrderByCreatedOnDesc(Long customerId);
}
