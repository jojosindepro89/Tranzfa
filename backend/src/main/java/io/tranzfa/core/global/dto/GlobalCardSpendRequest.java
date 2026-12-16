package io.tranzfa.core.global.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class GlobalCardSpendRequest {
    @NotBlank(message = "Merchant name is required")
    private String merchantName;

    @DecimalMin(value = "0.01", message = "Spend amount must be positive")
    private double amount;

    private String fundingAsset;

    private String pin;
}
