package io.tranzfa.core.ai.dto;

import java.util.List;

public record AiInvoiceDraftResponse(
        boolean success,
        String source,
        String title,
        String customerName,
        String customerContact,
        int dueDays,
        String notes,
        List<AiInvoiceDraftItem> items,
        String message) {

    public static AiInvoiceDraftResponse success(
            String title,
            String customerName,
            String customerContact,
            int dueDays,
            String notes,
            List<AiInvoiceDraftItem> items) {
        return new AiInvoiceDraftResponse(
                true,
                "ai",
                title,
                customerName,
                customerContact,
                dueDays,
                notes,
                items,
                null
        );
    }

    public static AiInvoiceDraftResponse unavailable(String message) {
        return new AiInvoiceDraftResponse(
                false,
                "unavailable",
                null,
                null,
                null,
                0,
                null,
                List.of(),
                message
        );
    }
}
