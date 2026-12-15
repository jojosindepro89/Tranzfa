package io.tranzfa.core.support.model.entity;

import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.common.model.entity.BaseEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

@Entity
@Table(name = "dispute_tickets")
@Getter
@Setter
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class DisputeTicket extends BaseEntity {

    @Column(name = "ticket_number", nullable = false, unique = true, length = 64)
    private String ticketNumber;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "customer_id", nullable = false)
    private Customer customer;

    @Column(name = "transaction_reference", nullable = false, length = 128)
    private String transactionReference;

    @Column(name = "category", nullable = false, length = 128)
    private String category;

    @Column(name = "description", length = 1000)
    private String description;

    @Column(name = "disputed_amount", nullable = false)
    private Long disputedAmount;

    @Column(name = "currency", nullable = false, length = 8)
    @Builder.Default
    private String currency = "NGN";

    @Column(name = "status", nullable = false, length = 32)
    @Builder.Default
    private String status = "OPEN";

    @Column(name = "resolution_note", length = 512)
    private String resolutionNote;
}
