package io.tranzfa.core.auth.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.Data;

@Data
public class PushTokenRequest {
    @NotBlank @Size(max = 2048)
    private String token;
    @NotBlank @Size(max = 16)
    private String platform;
    @Size(max = 128)
    private String deviceId;
}
