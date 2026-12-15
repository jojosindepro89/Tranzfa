package io.tranzfa.core.support.dto;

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
public class DisputeCreateRequest {

    @NotBlank(message = "Transaction reference is required")
    private String reference;

    @NotBlank(message = "Dispute category is required")
    private String category;

    private String description;

    @DecimalMin(value = "1.0", message = "Disputed amount must be positive")
    private double amount;

    private String currency;
}
