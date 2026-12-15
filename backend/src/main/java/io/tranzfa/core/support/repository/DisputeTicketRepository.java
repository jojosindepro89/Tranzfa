package io.tranzfa.core.support.repository;

import io.tranzfa.core.support.model.entity.DisputeTicket;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface DisputeTicketRepository extends JpaRepository<DisputeTicket, Long> {
    List<DisputeTicket> findAllByCustomerIdOrderByCreatedOnDesc(Long customerId);
    Optional<DisputeTicket> findByTicketNumberAndCustomerId(String ticketNumber, Long customerId);
}
