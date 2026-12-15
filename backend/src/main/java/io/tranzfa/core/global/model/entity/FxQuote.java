package io.tranzfa.core.global.model.entity;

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

import java.math.BigDecimal;
import java.time.Instant;

@Entity
@Table(name = "fx_quotes")
@Getter
@Setter
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class FxQuote extends BaseEntity {

    @Column(name = "quote_id", nullable = false, unique = true, length = 64)
    private String quoteId;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "customer_id", nullable = false)
    private Customer customer;

    @Column(name = "source_currency", nullable = false, length = 16)
    private String sourceCurrency;

    @Column(name = "destination_currency", nullable = false, length = 16)
    private String destinationCurrency;

    @Column(name = "source_amount", nullable = false, precision = 19, scale = 6)
    private BigDecimal sourceAmount;

    @Column(name = "destination_amount", nullable = false, precision = 19, scale = 6)
    private BigDecimal destinationAmount;

    @Column(name = "exchange_rate", nullable = false, precision = 19, scale = 8)
    private BigDecimal exchangeRate;

    @Column(name = "fee", nullable = false, precision = 19, scale = 4)
    @Builder.Default
    private BigDecimal fee = BigDecimal.ZERO;

    @Column(name = "spread", nullable = false, length = 32)
    @Builder.Default
    private String spread = "0.25%";

    @Column(name = "status", nullable = false, length = 32)
    @Builder.Default
    private String status = "ACTIVE";

    @Column(name = "expires_at", nullable = false)
    private Instant expiresAt;
}
