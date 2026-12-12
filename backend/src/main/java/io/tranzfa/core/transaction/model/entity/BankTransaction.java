package io.tranzfa.core.transaction.model.entity;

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
@Table(name = "transactions")
@Getter
@Setter
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class BankTransaction extends BaseEntity {

    @Column(name = "reference", nullable = false, unique = true, length = 64)
    private String reference;

    @Column(name = "idempotency_key", nullable = false, unique = true, length = 128)
    private String idempotencyKey;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "customer_id", nullable = false)
    private Customer customer;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "account_id", nullable = false)
    private Account account;

    @Column(name = "amount", nullable = false)
    private Long amount;

    @Column(name = "fee", nullable = false)
    @Builder.Default
    private Long fee = 0L;

    @Column(name = "currency", nullable = false, length = 8)
    @Builder.Default
    private String currency = "NGN";

    @Column(name = "type", nullable = false, length = 16)
    private String type;

    @Column(name = "category", nullable = false, length = 32)
    private String category;

    @Column(name = "title", nullable = false)
    private String title;

    @Column(name = "narration", length = 512)
    private String narration;

    @Column(name = "status", nullable = false, length = 32)
    @Builder.Default
    private String status = "PENDING";

    @Column(name = "recipient_name")
    private String recipientName;

    @Column(name = "recipient_account", length = 64)
    private String recipientAccount;

    @Column(name = "recipient_bank_code", length = 32)
    private String recipientBankCode;

    @Column(name = "recipient_bank_name", length = 128)
    private String recipientBankName;

    @Column(name = "failure_reason", length = 512)
    private String failureReason;
}
