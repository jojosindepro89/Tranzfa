package io.tranzfa.core.ai.dto;

public record AiInsightResponse(
        boolean success,
        String badge,
        String headline,
        String highlightValue,
        String summary,
        String recommendation,
        String actionRoute,
        String message) {

    public static AiInsightResponse success(
            String badge,
            String headline,
            String highlightValue,
            String summary,
            String recommendation,
            String actionRoute) {
        return new AiInsightResponse(
                true,
                badge,
                headline,
                highlightValue,
                summary,
                recommendation,
                actionRoute,
                null
        );
    }

    public static AiInsightResponse unavailable(String message) {
        return new AiInsightResponse(
                false,
                "SMART INSIGHT",
                "Connect Tranzfa AI",
                null,
                null,
                null,
                null,
                message
        );
    }
}
