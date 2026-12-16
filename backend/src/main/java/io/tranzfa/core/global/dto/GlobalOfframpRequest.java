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
public class GlobalOfframpRequest {

    @NotBlank(message = "Source dollar or stablecoin asset is required")
    private String sourceAsset;

    @DecimalMin(value = "1.00", message = "Minimum cash-out amount is 1.00")
    private double amount;

    @NotBlank(message = "4-digit PIN is required")
    private String pin;

    @Builder.Default
    private String settlementTarget = "WALLET"; // WALLET or BANK

    private String destinationBankCode;
    private String destinationBankName;
    private String destinationAccountNumber;
    private String destinationAccountName;
}
