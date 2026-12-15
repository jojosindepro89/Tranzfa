package io.tranzfa.core.collections.dto;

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
public class CollectionPayRequest {

    @NotBlank(message = "Collection group code is required")
    private String groupCode;

    @NotBlank(message = "Biller code is required")
    private String billerCode;

    private String billerName;

    @NotBlank(message = "Payer reference or RRR is required")
    private String reference;

    private String customerName;

    @DecimalMin(value = "100.0", message = "Minimum collection amount is ₦100.00")
    private double amount;

    private String idempotencyKey;
}
