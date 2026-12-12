package io.tranzfa.core.ai.dto;

public record AiChatResponse(boolean success, String reply, String message) {
    public static AiChatResponse success(String reply) {
        return new AiChatResponse(true, reply, null);
    }

    public static AiChatResponse unavailable() {
        return new AiChatResponse(false, null, "Tranzfa AI is temporarily unavailable. Please try again later.");
    }

    public static AiChatResponse unavailable(String message) {
        return new AiChatResponse(false, null, message);
    }
}
