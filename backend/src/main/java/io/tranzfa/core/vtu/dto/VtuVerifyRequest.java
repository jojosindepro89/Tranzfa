package io.tranzfa.core.vtu.dto;

import jakarta.validation.constraints.NotBlank;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class VtuVerifyRequest {

    @NotBlank(message = "Provider service code is required")
    private String serviceCode;

    @NotBlank(message = "Meter or smartcard number is required")
    private String accountNumber;

    @NotBlank(message = "Verification type is required")
    private String type;
}
