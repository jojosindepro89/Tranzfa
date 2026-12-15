package io.tranzfa.core.support.model.entity;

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
@Table(name = "support_call_sessions")
@Getter
@Setter
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class SupportCallSession extends BaseEntity {

    @Column(name = "call_reference", nullable = false, unique = true, length = 64)
    private String callReference;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "customer_id", nullable = false)
    private Customer customer;

    @Column(name = "channel", nullable = false, length = 32)
    @Builder.Default
    private String channel = "IN_APP_VOICE";

    @Column(name = "queue_name", nullable = false, length = 64)
    @Builder.Default
    private String queueName = "GENERAL_SUPPORT";

    @Column(name = "status", nullable = false, length = 32)
    @Builder.Default
    private String status = "RINGING";

    @Column(name = "duration_seconds", nullable = false)
    @Builder.Default
    private Integer durationSeconds = 0;

    @Column(name = "callback_phone", length = 32)
    private String callbackPhone;

    @Column(name = "notes", length = 512)
    private String notes;
}
