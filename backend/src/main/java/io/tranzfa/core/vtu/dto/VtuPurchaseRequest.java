package io.tranzfa.core.vtu.dto;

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
public class VtuPurchaseRequest {

    @NotBlank(message = "Bill category is required")
    private String category;

    @NotBlank(message = "Service provider code is required")
    private String serviceCode;

    private String phone;
    private String accountNumber;
    private String meterType;

    @DecimalMin(value = "50.0", message = "Minimum bill payment amount is ₦50.00")
    private double amount;

    private String planId;
    private String planName;
    private String idempotencyKey;
    private Boolean ported;
}
