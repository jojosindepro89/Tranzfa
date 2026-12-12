package io.tranzfa.core.card.dto;

import io.tranzfa.core.card.model.entity.PaymentCard;
import lombok.Builder;

import java.time.Instant;

@Builder
public record PaymentCardResponse(
        Long id,
        String maskedPan,
        String cardholderName,
        String cardType,
        String cardBrand,
        Integer expiryMonth,
        Integer expiryYear,
        String status,
        Long dailyLimit,
        boolean pushedToWallet,
        String externalCardId,
        Instant createdOn
) {
    public static PaymentCardResponse from(PaymentCard card) {
        return PaymentCardResponse.builder()
                .id(card.getId())
                .maskedPan(card.getMaskedPan())
                .cardholderName(card.getCardholderName())
                .cardType(card.getCardType())
                .cardBrand(card.getCardBrand())
                .expiryMonth(card.getExpiryMonth())
                .expiryYear(card.getExpiryYear())
                .status(card.getStatus())
                .dailyLimit(card.getDailyLimit())
                .pushedToWallet(card.isPushedToWallet())
                .externalCardId(card.getExternalCardId())
                .createdOn(card.getCreatedOn())
                .build();
    }
}
