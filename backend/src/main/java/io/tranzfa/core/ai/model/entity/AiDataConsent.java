package io.tranzfa.core.ai.model.entity;

import io.tranzfa.core.auth.model.entity.Identity;
import io.tranzfa.core.common.model.entity.BaseEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.OneToOne;
import jakarta.persistence.Table;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.Instant;

@Entity
@Table(name = "ai_data_consents")
@Getter @Setter @Builder @NoArgsConstructor @AllArgsConstructor
public class AiDataConsent extends BaseEntity {
    @OneToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "identity_id", nullable = false, unique = true)
    private Identity identity;

    @Column(name = "account_data_allowed", nullable = false)
    private boolean accountDataAllowed;

    @Column(name = "consented_at")
    private Instant consentedAt;

    @Column(name = "notice_version", nullable = false, length = 32)
    private String noticeVersion;
}
