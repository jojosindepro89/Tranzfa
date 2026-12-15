package io.tranzfa.core.ai.dto;

public record AiInvoiceDraftItem(
        String description,
        int quantity,
        double unitPrice) {
}
