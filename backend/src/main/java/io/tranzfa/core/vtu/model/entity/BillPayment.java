package io.tranzfa.core.vtu.model.entity;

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
@Table(name = "bill_payments")
@Getter
@Setter
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class BillPayment extends BaseEntity {

    @OneToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "transaction_id", nullable = false, unique = true)
    private BankTransaction transaction;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "customer_id", nullable = false)
    private Customer customer;

    @Column(name = "category", nullable = false, length = 32)
    private String category;

    @Column(name = "provider_code", nullable = false, length = 64)
    private String providerCode;

    @Column(name = "package_plan_id", length = 64)
    private String packagePlanId;

    @Column(name = "customer_identifier", nullable = false, length = 128)
    private String customerIdentifier;

    @Column(name = "customer_name")
    private String customerName;

    @Column(name = "amount", nullable = false)
    private Long amount;

    @Column(name = "token", length = 128)
    private String token;

    @Column(name = "units", length = 64)
    private String units;

    @Column(name = "external_reference", length = 128)
    private String externalReference;

    @Column(name = "status", nullable = false, length = 32)
    @Builder.Default
    private String status = "PENDING";
}
