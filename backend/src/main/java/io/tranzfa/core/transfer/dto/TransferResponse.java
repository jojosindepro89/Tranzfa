package io.tranzfa.core.transfer.dto;

import io.tranzfa.core.transaction.model.entity.BankTransaction;
import lombok.Builder;

import java.math.BigDecimal;
import java.time.Instant;

@Builder
public record TransferResponse(
        String reference,
        String idempotencyKey,
        String status,
        long amountMinor,
        BigDecimal amount,
        BigDecimal fee,
        long feeMinor,
        String currency,
        String sessionId,
        String recipientName,
        String recipientAccount,
        String destinationBankCode,
        String message,
        Instant createdOn
) {
    public static TransferResponse from(BankTransaction tx, String sessionId, String message) {
        return TransferResponse.builder()
                .reference(tx.getReference())
                .idempotencyKey(tx.getIdempotencyKey())
                .status(tx.getStatus())
                .amountMinor(tx.getAmount())
                .amount(BigDecimal.valueOf(tx.getAmount(), 2))
                .fee(BigDecimal.valueOf(tx.getFee(), 2))
                .feeMinor(tx.getFee())
                .currency(tx.getCurrency())
                .sessionId(sessionId)
                .recipientName(tx.getRecipientName())
                .recipientAccount(tx.getRecipientAccount())
                .destinationBankCode(tx.getRecipientBankCode())
                .message(message)
                .createdOn(tx.getCreatedOn())
                .build();
    }
}
