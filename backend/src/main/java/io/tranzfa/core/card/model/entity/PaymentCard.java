package io.tranzfa.core.card.model.entity;

import io.tranzfa.core.account.model.entity.Account;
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
@Table(name = "payment_cards")
@Getter
@Setter
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class PaymentCard extends BaseEntity {

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "customer_id", nullable = false)
    private Customer customer;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "account_id", nullable = false)
    private Account account;

    @Column(name = "masked_pan", nullable = false, length = 32)
    private String maskedPan;

    @Column(name = "cardholder_name", nullable = false)
    private String cardholderName;

    @Column(name = "card_type", nullable = false, length = 32)
    @Builder.Default
    private String cardType = "VIRTUAL";

    @Column(name = "card_brand", nullable = false, length = 32)
    @Builder.Default
    private String cardBrand = "VISA";

    @Column(name = "expiry_month", nullable = false)
    private Integer expiryMonth;

    @Column(name = "expiry_year", nullable = false)
    private Integer expiryYear;

    @Column(name = "status", nullable = false, length = 32)
    @Builder.Default
    private String status = "ACTIVE";

    @Column(name = "daily_limit", nullable = false)
    @Builder.Default
    private Long dailyLimit = 500_000_000L;

    @Column(name = "is_pushed_to_wallet", nullable = false)
    @Builder.Default
    private boolean pushedToWallet = false;

    @Column(name = "external_card_id", length = 128)
    private String externalCardId;
}
