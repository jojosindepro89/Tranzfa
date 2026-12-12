package io.tranzfa.core.ai.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Size;

import java.util.List;
import java.util.Map;

public record AiChatRequest(
        @Size(max = 2000) String message,
        @Size(max = 12) List<@Valid AiChatMessage> history,
        @Size(max = 20) Map<String, Object> accountContext,
        @Size(max = 4) List<@Valid AiChatAttachment> attachments) {

    public AiChatRequest(String message, List<AiChatMessage> history) {
        this(message, history, null, null);
    }

    public AiChatRequest(String message, List<AiChatMessage> history, Map<String, Object> accountContext) {
        this(message, history, accountContext, null);
    }
}
