package io.tranzfa.core.collections.model.entity;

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
@Table(name = "collection_payments")
@Getter
@Setter
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CollectionPayment extends BaseEntity {

    @OneToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "transaction_id", nullable = false, unique = true)
    private BankTransaction transaction;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "customer_id", nullable = false)
    private Customer customer;

    @Column(name = "group_code", nullable = false, length = 32)
    private String groupCode;

    @Column(name = "biller_code", nullable = false, length = 64)
    private String billerCode;

    @Column(name = "biller_name", nullable = false, length = 160)
    private String billerName;

    @Column(name = "payer_reference", nullable = false, length = 128)
    private String payerReference;

    @Column(name = "customer_name")
    private String customerName;

    @Column(name = "amount", nullable = false)
    private Long amount;

    @Column(name = "fee", nullable = false)
    @Builder.Default
    private Long fee = 0L;

    @Column(name = "currency", nullable = false, length = 8)
    @Builder.Default
    private String currency = "NGN";

    @Column(name = "receipt_token", length = 128)
    private String receiptToken;

    @Column(name = "provider_name", nullable = false, length = 32)
    @Builder.Default
    private String providerName = "SANDBOX";

    @Column(name = "external_reference", length = 128)
    private String externalReference;

    @Column(name = "status", nullable = false, length = 32)
    @Builder.Default
    private String status = "COMPLETED";
}
