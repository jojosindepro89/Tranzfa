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

import java.math.BigDecimal;

@Entity
@Table(name = "fx_swaps")
@Getter
@Setter
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class FxSwap extends BaseEntity {

    @OneToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "transaction_id", nullable = false, unique = true)
    private BankTransaction transaction;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "customer_id", nullable = false)
    private Customer customer;

    @Column(name = "reference", nullable = false, unique = true, length = 64)
    private String reference;

    @Column(name = "from_asset", nullable = false, length = 16)
    private String fromAsset;

    @Column(name = "to_asset", nullable = false, length = 16)
    private String toAsset;

    @Column(name = "from_amount", nullable = false, precision = 19, scale = 6)
    private BigDecimal fromAmount;

    @Column(name = "to_amount", nullable = false, precision = 19, scale = 6)
    private BigDecimal toAmount;

    @Column(name = "execution_rate", nullable = false, precision = 19, scale = 8)
    private BigDecimal executionRate;

    @Column(name = "fee", nullable = false, precision = 19, scale = 4)
    @Builder.Default
    private BigDecimal fee = BigDecimal.ZERO;

    @Column(name = "status", nullable = false, length = 32)
    @Builder.Default
    private String status = "SUCCESSFUL";
}
