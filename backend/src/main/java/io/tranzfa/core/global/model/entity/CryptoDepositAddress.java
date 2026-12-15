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

@Entity
@Table(name = "crypto_deposit_addresses")
@Getter
@Setter
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CryptoDepositAddress extends BaseEntity {

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "customer_id", nullable = false)
    private Customer customer;

    @Column(name = "asset", nullable = false, length = 16)
    private String asset;

    @Column(name = "network", nullable = false, length = 32)
    private String network;

    @Column(name = "address", nullable = false, length = 160)
    private String address;

    @Column(name = "memo_tag", length = 64)
    private String memoTag;

    @Column(name = "provider_name", nullable = false, length = 32)
    @Builder.Default
    private String providerName = "CUSTODY_SANDBOX";
}
