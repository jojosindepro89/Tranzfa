package io.tranzfa.core.auth.model.entity;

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
@Table(name = "push_device_tokens")
@Getter @Setter @Builder @NoArgsConstructor @AllArgsConstructor
public class PushDeviceToken extends BaseEntity {
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "identity_id", nullable = false)
    private Identity identity;

    @Column(name = "token", nullable = false, unique = true, length = 2048)
    private String token;

    @Column(name = "platform", nullable = false, length = 16)
    private String platform;

    @Column(name = "device_id", length = 128)
    private String deviceId;
}
