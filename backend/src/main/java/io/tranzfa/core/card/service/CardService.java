package io.tranzfa.core.card.service;

import io.tranzfa.core.account.model.entity.Account;
import io.tranzfa.core.account.model.entity.ExternalAccountMapping;
import io.tranzfa.core.account.repository.AccountRepository;
import io.tranzfa.core.account.repository.ExternalAccountMappingRepository;
import io.tranzfa.core.audit.service.AuditService;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.service.CustomerNotificationService;
import io.tranzfa.core.banking.provider.CoreBankingProvider;
import io.tranzfa.core.banking.provider.ProviderCardIssueRequest;
import io.tranzfa.core.banking.provider.ProviderCardIssueResponse;
import io.tranzfa.core.card.dto.IssueCardRequest;
import io.tranzfa.core.card.dto.PaymentCardResponse;
import io.tranzfa.core.card.model.entity.PaymentCard;
import io.tranzfa.core.card.repository.PaymentCardRepository;
import io.tranzfa.core.common.exception.ResourceNotFoundException;
import io.tranzfa.core.common.exception.ValidationException;
import io.tranzfa.core.transaction.service.CbnLimitPolicyService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Set;

@Slf4j
@Service
@RequiredArgsConstructor
public class CardService {

    private static final Set<String> SUPPORTED_BRANDS = Set.of("VISA", "MASTERCARD", "VERVE");
    private static final Set<String> SUPPORTED_TYPES = Set.of("VIRTUAL", "PHYSICAL");

    private final CoreBankingProvider coreBankingProvider;
    private final AccountRepository accountRepository;
    private final ExternalAccountMappingRepository externalAccountMappingRepository;
    private final PaymentCardRepository paymentCardRepository;
    private final CbnLimitPolicyService cbnLimitPolicyService;
    private final CustomerNotificationService customerNotificationService;
    private final AuditService auditService;

    @Transactional
    public PaymentCardResponse issueCard(Customer customer, IssueCardRequest request) {
        String brand = request.getCardBrand().trim().toUpperCase();
        String type = request.getCardType().trim().toUpperCase();
        if (!SUPPORTED_BRANDS.contains(brand)) {
            throw new ValidationException("Unsupported card brand. Choose VISA, MASTERCARD, or VERVE.");
        }
        if (!SUPPORTED_TYPES.contains(type)) {
            throw new ValidationException("Unsupported card type. Choose VIRTUAL or PHYSICAL.");
        }

        Account account = accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(customer.getId(), "NGN")
                .orElseThrow(() -> new ResourceNotFoundException("Primary NGN account not found."));

        long tierDailyMax = cbnLimitPolicyService.resolveDailyLimitMinor(customer.getKycTier());
        long boundedDailyLimit = Math.min(request.getDailyLimitMinor(), tierDailyMax);

        var extMapping = externalAccountMappingRepository.findByAccountIdAndIsPrimaryTrue(account.getId());
        String externalAccountId = extMapping.map(ExternalAccountMapping::getExternalAccountId).orElse(null);
        String externalCustomerId = extMapping.map(ExternalAccountMapping::getExternalCustomerId).orElse(null);

        ProviderCardIssueResponse issued = coreBankingProvider.issueCard(ProviderCardIssueRequest.builder()
                .customerId(customer.getId())
                .externalCustomerId(externalCustomerId)
                .externalAccountId(externalAccountId)
                .accountNumber(account.getAccountNumber())
                .cardBrand(brand)
                .cardType(type)
                .cardholderName(request.getCardholderName().trim())
                .dailyLimitMinor(boundedDailyLimit)
                .currency(account.getCurrency())
                .build());

        PaymentCard card = paymentCardRepository.save(PaymentCard.builder()
                .customer(customer)
                .account(account)
                .maskedPan(issued.maskedPan())
                .cardholderName(request.getCardholderName().trim())
                .cardBrand(brand)
                .cardType(type)
                .expiryMonth(issued.expiryMonth())
                .expiryYear(issued.expiryYear())
                .status(issued.status())
                .dailyLimit(boundedDailyLimit)
                .pushedToWallet(false)
                .externalCardId(issued.externalCardId())
                .build());

        customerNotificationService.publish(customer.getIdentity(),
                brand + " Card Issued",
                "Your new " + type.toLowerCase() + " " + brand + " card is active.",
                "security");
        auditService.record(customer.getIdentity().getId(), "CARD_ISSUED", "PAYMENT_CARD",
                String.valueOf(card.getId()), brand + " " + type + " card issued via " + coreBankingProvider.getProviderName());

        return PaymentCardResponse.from(card);
    }

    @Transactional(readOnly = true)
    public List<PaymentCardResponse> listCards(Long customerId) {
        return paymentCardRepository.findAllByCustomerIdOrderByCreatedOnDesc(customerId).stream()
                .map(PaymentCardResponse::from)
                .toList();
    }

    @Transactional
    public PaymentCardResponse updateStatus(Customer customer, Long cardId, String newStatus) {
        PaymentCard card = paymentCardRepository.findByIdAndCustomerId(cardId, customer.getId())
                .orElseThrow(() -> new ResourceNotFoundException("Payment card not found."));
        card.setStatus(newStatus);
        PaymentCard saved = paymentCardRepository.save(card);
        auditService.record(customer.getIdentity().getId(), "CARD_" + newStatus, "PAYMENT_CARD",
                String.valueOf(saved.getId()), "Card status changed to " + newStatus);
        return PaymentCardResponse.from(saved);
    }
}
