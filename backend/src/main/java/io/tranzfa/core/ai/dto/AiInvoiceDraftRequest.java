package io.tranzfa.core.ai.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record AiInvoiceDraftRequest(
        @NotBlank @Size(max = 1000) String prompt,
        @Size(max = 100) String businessName) {
}
