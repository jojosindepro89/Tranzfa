package io.tranzfa.core.transaction.model.entity;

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
@Table(name = "external_transaction_mappings")
@Getter
@Setter
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class ExternalTransactionMapping extends BaseEntity {

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "transaction_id", nullable = false)
    private BankTransaction transaction;

    @Column(name = "provider", nullable = false, length = 64)
    private String provider;

    @Column(name = "external_reference", length = 128)
    private String externalReference;

    @Column(name = "session_id", length = 64)
    private String sessionId;

    @Column(name = "response_code", length = 16)
    private String responseCode;

    @Column(name = "response_message", length = 512)
    private String responseMessage;

    @Column(name = "raw_payload")
    private String rawPayload;
}
