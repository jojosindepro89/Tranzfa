package io.tranzfa.core.global.dto;

import jakarta.validation.constraints.NotBlank;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class FxConvertRequest {
    @NotBlank(message = "Quote ID is required")
    private String quoteId;

    @NotBlank(message = "4-digit PIN is required")
    private String pin;
}
