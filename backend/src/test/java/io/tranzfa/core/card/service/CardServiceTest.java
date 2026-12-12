package io.tranzfa.core.card.service;

import io.tranzfa.core.account.model.entity.Account;
import io.tranzfa.core.account.model.entity.ExternalAccountMapping;
import io.tranzfa.core.account.repository.AccountRepository;
import io.tranzfa.core.account.repository.ExternalAccountMappingRepository;
import io.tranzfa.core.audit.service.AuditService;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.model.entity.Identity;
import io.tranzfa.core.auth.model.enums.KycTier;
import io.tranzfa.core.auth.service.CustomerNotificationService;
import io.tranzfa.core.banking.provider.CoreBankingProvider;
import io.tranzfa.core.banking.provider.ProviderCardIssueResponse;
import io.tranzfa.core.card.dto.IssueCardRequest;
import io.tranzfa.core.card.dto.PaymentCardResponse;
import io.tranzfa.core.card.model.entity.PaymentCard;
import io.tranzfa.core.card.repository.PaymentCardRepository;
import io.tranzfa.core.common.exception.ValidationException;
import io.tranzfa.core.transaction.service.CbnLimitPolicyService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class CardServiceTest {

    @Mock private CoreBankingProvider coreBankingProvider;
    @Mock private AccountRepository accountRepository;
    @Mock private ExternalAccountMappingRepository externalAccountMappingRepository;
    @Mock private PaymentCardRepository paymentCardRepository;
    @Mock private CbnLimitPolicyService cbnLimitPolicyService;
    @Mock private CustomerNotificationService customerNotificationService;
    @Mock private AuditService auditService;

    private CardService cardService;
    private Customer customer;
    private Account account;

    @BeforeEach
    void setUp() {
        cardService = new CardService(
                coreBankingProvider, accountRepository, externalAccountMappingRepository,
                paymentCardRepository, cbnLimitPolicyService, customerNotificationService, auditService);
        Identity identity = Identity.builder().publicId("id_1").build();
        identity.setId(1L);
        customer = Customer.builder().identity(identity).kycTier(KycTier.TIER_1).build();
        customer.setId(10L);
        account = Account.builder().customer(customer).accountNumber("3019283746").currency("NGN").build();
        account.setId(20L);
    }

    @Test
    @DisplayName("Should issue payment card capped at customer CBN tier limit")
    void shouldIssueCardCappedAtTierLimit() {
        IssueCardRequest req = IssueCardRequest.builder()
                .cardBrand("mastercard")
                .cardType("virtual")
                .cardholderName("Ada Okafor")
                .dailyLimitMinor(50_000_000L) // requests ₦500k on Tier 1 (max ₦50k)
                .build();

        when(accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(10L, "NGN")).thenReturn(Optional.of(account));
        when(cbnLimitPolicyService.resolveDailyLimitMinor(KycTier.TIER_1)).thenReturn(5_000_000L);
        when(externalAccountMappingRepository.findByAccountIdAndIsPrimaryTrue(20L))
                .thenReturn(Optional.of(ExternalAccountMapping.builder().externalAccountId("ut_1").build()));
        when(coreBankingProvider.issueCard(any())).thenReturn(ProviderCardIssueResponse.builder()
                .externalCardId("ut_card_1")
                .maskedPan("5399 **** **** 8821")
                .expiryMonth(12)
                .expiryYear(2030)
                .status("ACTIVE")
                .build());
        when(paymentCardRepository.save(any(PaymentCard.class))).thenAnswer(inv -> {
            PaymentCard c = inv.getArgument(0);
            c.setId(77L);
            return c;
        });

        PaymentCardResponse res = cardService.issueCard(customer, req);

        assertThat(res.cardBrand()).isEqualTo("MASTERCARD");
        assertThat(res.dailyLimit()).isEqualTo(5_000_000L);
        assertThat(res.maskedPan()).isEqualTo("5399 **** **** 8821");
    }

    @Test
    @DisplayName("Should reject unsupported card brands")
    void shouldRejectInvalidCardBrand() {
        IssueCardRequest req = IssueCardRequest.builder()
                .cardBrand("AMEX")
                .cardType("VIRTUAL")
                .cardholderName("Ada")
                .build();

        assertThatThrownBy(() -> cardService.issueCard(customer, req))
                .isInstanceOf(ValidationException.class);
    }
}
