package io.tranzfa.core.global.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.util.Map;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class GlobalTransferRequest {
    @NotBlank(message = "Recipient type is required")
    private String recipientType;

    @NotBlank(message = "Recipient name or identifier is required")
    private String recipient;

    @DecimalMin(value = "0.01", message = "Amount must be positive")
    private double amount;

    @NotBlank(message = "Currency is required")
    private String currency;

    private String network;
    private Map<String, Object> bankDetails;
    private String memo;
}
