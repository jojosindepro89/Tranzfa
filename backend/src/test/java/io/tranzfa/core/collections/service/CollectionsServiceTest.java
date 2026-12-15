package io.tranzfa.core.collections.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import io.tranzfa.core.account.model.entity.Account;
import io.tranzfa.core.account.model.enums.AccountStatus;
import io.tranzfa.core.account.repository.AccountRepository;
import io.tranzfa.core.audit.service.AuditService;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.model.entity.Identity;
import io.tranzfa.core.auth.model.enums.KycTier;
import io.tranzfa.core.auth.service.CustomerNotificationService;
import io.tranzfa.core.collections.dto.CollectionPayRequest;
import io.tranzfa.core.collections.dto.CollectionValidateRequest;
import io.tranzfa.core.collections.model.entity.CollectionPayment;
import io.tranzfa.core.collections.repository.CollectionPaymentRepository;
import io.tranzfa.core.config.CollectionsProperties;
import io.tranzfa.core.transaction.model.entity.BankTransaction;
import io.tranzfa.core.transaction.repository.BankTransactionRepository;
import io.tranzfa.core.transaction.repository.LedgerEntryRepository;
import io.tranzfa.core.transaction.service.CbnLimitPolicyService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.Map;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class CollectionsServiceTest {

    @Mock private AccountRepository accountRepository;
    @Mock private BankTransactionRepository bankTransactionRepository;
    @Mock private LedgerEntryRepository ledgerEntryRepository;
    @Mock private CollectionPaymentRepository collectionPaymentRepository;
    @Mock private CbnLimitPolicyService cbnLimitPolicyService;
    @Mock private CustomerNotificationService customerNotificationService;
    @Mock private AuditService auditService;

    private CollectionsService collectionsService;
    private Customer customer;
    private Account account;

    @BeforeEach
    void setUp() {
        CollectionsProperties props = new CollectionsProperties("remita", "", "", "", 100.0);
        collectionsService = new CollectionsService(
                props, new ObjectMapper(), accountRepository, bankTransactionRepository,
                ledgerEntryRepository, collectionPaymentRepository,
                cbnLimitPolicyService, customerNotificationService, auditService);

        Identity identity = Identity.builder().publicId("id_col_1").build();
        identity.setId(1L);
        customer = Customer.builder()
                .identity(identity)
                .firstName("Ada")
                .lastName("Obi")
                .kycTier(KycTier.TIER_2)
                .build();
        customer.setId(10L);

        account = Account.builder()
                .customer(customer)
                .accountNumber("3019283746")
                .currency("NGN")
                .status(AccountStatus.ACTIVE)
                .availableBalance(1_000_000L)
                .ledgerBalance(1_000_000L)
                .build();
        account.setId(20L);
    }

    @Test
    @DisplayName("Should validate Remita RRR reference and return resolved biller details")
    void shouldValidateRrrReference() {
        Map<String, Object> res = collectionsService.validateReference(CollectionValidateRequest.builder()
                .groupCode("GOV_TAX")
                .billerCode("REMITA_RRR")
                .reference("290481726354")
                .build());

        assertThat(res.get("valid")).isEqualTo(true);
        assertThat(res.get("billerName")).isEqualTo("Remita (RRR Invoice)");
    }

    @Test
    @DisplayName("Should debit amount + ₦100 fee atomically and issue collection receipt token")
    void shouldPayCollectionAndIssueReceiptToken() {
        when(bankTransactionRepository.findByIdempotencyKey("col-idem-1")).thenReturn(Optional.empty());
        when(accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(10L, "NGN")).thenReturn(Optional.of(account));
        when(accountRepository.findByIdWithLock(20L)).thenReturn(Optional.of(account));
        when(bankTransactionRepository.save(any(BankTransaction.class))).thenAnswer(inv -> {
            BankTransaction tx = inv.getArgument(0);
            tx.setId(91L);
            return tx;
        });
        when(collectionPaymentRepository.save(any(CollectionPayment.class))).thenAnswer(inv -> {
            CollectionPayment p = inv.getArgument(0);
            p.setId(12L);
            return p;
        });

        Map<String, Object> res = collectionsService.payCollection(customer, CollectionPayRequest.builder()
                .groupCode("GOV_TAX")
                .billerCode("REMITA_RRR")
                .reference("290481726354")
                .amount(5000.0)
                .idempotencyKey("col-idem-1")
                .build());

        assertThat(res.get("success")).isEqualTo(true);
        assertThat(res.get("receiptToken").toString()).startsWith("RRR-RCPT-");
        assertThat(account.getAvailableBalance()).isEqualTo(490_000L);
        verify(ledgerEntryRepository).save(any());
        verify(auditService).record(any(), any(), any(), any(), any());
    }
}
