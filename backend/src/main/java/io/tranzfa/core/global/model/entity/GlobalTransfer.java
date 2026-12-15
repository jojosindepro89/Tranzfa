package io.tranzfa.core.global.model.entity;

import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.common.model.entity.BaseEntity;
import io.tranzfa.core.transaction.model.entity.BankTransaction;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.OneToOne;
import jakarta.persistence.Table;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

@Entity
@Table(name = "global_transfers")
@Getter
@Setter
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class GlobalTransfer extends BaseEntity {

    @OneToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "transaction_id", nullable = false, unique = true)
    private BankTransaction transaction;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "customer_id", nullable = false)
    private Customer customer;

    @Column(name = "reference", nullable = false, unique = true, length = 64)
    private String reference;

    @Column(name = "recipient_type", nullable = false, length = 32)
    private String recipientType;

    @Column(name = "recipient_name", nullable = false, length = 160)
    private String recipientName;

    @Column(name = "destination_account", length = 160)
    private String destinationAccount;

    @Column(name = "currency", nullable = false, length = 16)
    private String currency;

    @Column(name = "network", length = 32)
    private String network;

    @Column(name = "amount_minor", nullable = false)
    private Long amountMinor;

    @Column(name = "fee_minor", nullable = false)
    @Builder.Default
    private Long feeMinor = 0L;

    @Column(name = "memo", length = 255)
    private String memo;

    @Column(name = "status", nullable = false, length = 32)
    @Builder.Default
    private String status = "COMPLETED";
}
