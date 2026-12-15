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
@Table(name = "support_tickets")
@Getter
@Setter
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class SupportTicket extends BaseEntity {

    @Column(name = "ticket_number", nullable = false, unique = true, length = 64)
    private String ticketNumber;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "customer_id", nullable = false)
    private Customer customer;

    @Column(name = "category", nullable = false, length = 128)
    private String category;

    @Column(name = "subject", nullable = false, length = 255)
    private String subject;

    @Column(name = "message_body", nullable = false, length = 4000)
    private String messageBody;

    @Column(name = "recipient_email", nullable = false, length = 160)
    @Builder.Default
    private String recipientEmail = "support@tranzfa.ng";

    @Column(name = "delivery_channel", nullable = false, length = 32)
    @Builder.Default
    private String deliveryChannel = "SUPPORT_DESK";

    @Column(name = "delivery_status", nullable = false, length = 32)
    @Builder.Default
    private String deliveryStatus = "LOGGED";

    @Column(name = "status", nullable = false, length = 32)
    @Builder.Default
    private String status = "OPEN";
}
