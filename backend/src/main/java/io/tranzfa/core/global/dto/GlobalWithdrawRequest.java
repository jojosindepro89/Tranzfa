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
public class GlobalWithdrawRequest {
    @NotBlank(message = "Asset is required")
    private String asset;

    @NotBlank(message = "Network is required")
    private String network;

    @NotBlank(message = "Destination wallet address is required")
    private String walletAddress;

    @DecimalMin(value = "0.01", message = "Withdrawal amount must be positive")
    private double amount;
}
