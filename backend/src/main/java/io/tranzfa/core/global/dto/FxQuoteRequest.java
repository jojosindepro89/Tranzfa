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
public class FxQuoteRequest {
    @NotBlank(message = "Source currency is required")
    private String sourceCurrency;

    @NotBlank(message = "Destination currency is required")
    private String destinationCurrency;

    @DecimalMin(value = "0.01", message = "Amount must be positive")
    private double amount;
}
