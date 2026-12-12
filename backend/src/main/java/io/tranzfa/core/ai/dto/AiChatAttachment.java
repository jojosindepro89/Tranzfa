package io.tranzfa.core.ai.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record AiChatAttachment(
        @NotBlank @Size(max = 160) String name,
        @NotBlank @Size(max = 100) String mimeType,
        @NotBlank String dataBase64) {
}
