package io.tranzfa.core.transaction.dto;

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
public class RecordActivityRequest {

    private String reference;

    @NotBlank(message = "Activity title is required")
    private String title;

    private String subtitle;

    private String category;

    private String currency;

    @DecimalMin(value = "0.0", message = "Amount cannot be negative")
    private double amount;

    private String status;

    private String recipientName;
}
