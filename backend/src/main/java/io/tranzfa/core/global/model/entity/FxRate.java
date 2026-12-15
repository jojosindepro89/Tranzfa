package io.tranzfa.core.global.model.entity;

import io.tranzfa.core.common.model.entity.BaseEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Table;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.math.BigDecimal;

@Entity
@Table(name = "fx_rates")
@Getter
@Setter
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class FxRate extends BaseEntity {

    @Column(name = "pair", nullable = false, unique = true, length = 16)
    private String pair;

    @Column(name = "rate", nullable = false, precision = 19, scale = 8)
    private BigDecimal rate;

    @Column(name = "spread_percent", nullable = false, precision = 8, scale = 4)
    @Builder.Default
    private BigDecimal spreadPercent = new BigDecimal("0.5000");

    @Column(name = "is_active", nullable = false)
    @Builder.Default
    private Boolean isActive = true;
}
