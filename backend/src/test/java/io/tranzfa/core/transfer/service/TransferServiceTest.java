package io.tranzfa.core.transfer.service;

import io.tranzfa.core.account.model.entity.Account;
import io.tranzfa.core.account.model.entity.ExternalAccountMapping;
import io.tranzfa.core.account.model.enums.AccountStatus;
import io.tranzfa.core.account.repository.AccountRepository;
import io.tranzfa.core.account.repository.ExternalAccountMappingRepository;
import io.tranzfa.core.audit.service.AuditService;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.model.entity.Identity;
import io.tranzfa.core.auth.model.entity.PinCredential;
import io.tranzfa.core.auth.model.enums.KycTier;
import io.tranzfa.core.auth.repository.PinCredentialRepository;
import io.tranzfa.core.auth.service.CustomerNotificationService;
import io.tranzfa.core.auth.service.PinService;
import io.tranzfa.core.banking.provider.CoreBankingProvider;
import io.tranzfa.core.banking.provider.ProviderTransferResponse;
import io.tranzfa.core.banking.provider.exception.BankingProviderException;
import io.tranzfa.core.common.exception.InsufficientBalanceException;
import io.tranzfa.core.config.AppProperties;
import io.tranzfa.core.transaction.model.entity.BankTransaction;
import io.tranzfa.core.transaction.model.entity.LedgerEntry;
import io.tranzfa.core.transaction.repository.BankTransactionRepository;
import io.tranzfa.core.transaction.repository.ExternalTransactionMappingRepository;
import io.tranzfa.core.transaction.repository.LedgerEntryRepository;
import io.tranzfa.core.transaction.service.CbnLimitPolicyService;
import io.tranzfa.core.transfer.dto.TransferRequest;
import io.tranzfa.core.transfer.dto.TransferResponse;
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
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class TransferServiceTest {

    @Mock private CoreBankingProvider coreBankingProvider;
    @Mock private AccountRepository accountRepository;
    @Mock private ExternalAccountMappingRepository externalAccountMappingRepository;
    @Mock private BankTransactionRepository bankTransactionRepository;
    @Mock private LedgerEntryRepository ledgerEntryRepository;
    @Mock private ExternalTransactionMappingRepository externalTransactionMappingRepository;
    @Mock private PinService pinService;
    @Mock private PinCredentialRepository pinCredentialRepository;
    @Mock private CbnLimitPolicyService cbnLimitPolicyService;
    @Mock private CustomerNotificationService customerNotificationService;
    @Mock private AuditService auditService;

    private TransferService transferService;
    private Customer customer;
    private Account account;

    @BeforeEach
    void setUp() {
        AppProperties appProps = new AppProperties(
                null, null, null, null,
                new AppProperties.Banking(50000, 200000, 10000000, 10.75, 20000, 24),
                null, null);
        transferService = new TransferService(
                coreBankingProvider, accountRepository, externalAccountMappingRepository,
                bankTransactionRepository, ledgerEntryRepository, externalTransactionMappingRepository,
                pinService, pinCredentialRepository, cbnLimitPolicyService,
                customerNotificationService, auditService, appProps);

        Identity identity = Identity.builder().publicId("id_1").build();
        identity.setId(1L);
        customer = Customer.builder().identity(identity).kycTier(KycTier.TIER_2).build();
        customer.setId(10L);
        account = Account.builder()
                .customer(customer)
                .accountNumber("3019283746")
                .currency("NGN")
                .status(AccountStatus.ACTIVE)
                .availableBalance(1_000_000L)
                .ledgerBalance(1_000_000L)
                .dailyLimit(20_000_000L)
                .build();
        account.setId(20L);
    }

    @Test
    @DisplayName("Should execute transfer, debit account with fee, write ledger entry, and map CBS reference")
    void shouldExecuteTransferCleanly() {
        TransferRequest req = TransferRequest.builder()
                .idempotencyKey("idem-100")
                .destinationBankCode("058")
                .destinationAccountNumber("0123456789")
                .destinationAccountName("Chidi Eze")
                .amountMinor(200_000L)
                .narration("Rent")
                .build();

        when(bankTransactionRepository.findByIdempotencyKey("idem-100")).thenReturn(Optional.empty());
        when(pinService.isPinSet(customer.getIdentity())).thenReturn(true);
        when(pinCredentialRepository.findByIdentityId(1L)).thenReturn(Optional.of(PinCredential.builder().isSet(true).build()));
        when(accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(10L, "NGN")).thenReturn(Optional.of(account));
        when(accountRepository.findByIdWithLock(20L)).thenReturn(Optional.of(account));
        when(bankTransactionRepository.save(any(BankTransaction.class))).thenAnswer(inv -> inv.getArgument(0));
        when(externalAccountMappingRepository.findByAccountIdAndIsPrimaryTrue(20L))
                .thenReturn(Optional.of(ExternalAccountMapping.builder().externalAccountId("ob_ext_1").build()));
        when(coreBankingProvider.getProviderName()).thenReturn("OREBAN");
        when(coreBankingProvider.executeTransfer(any())).thenReturn(ProviderTransferResponse.builder()
                .status("COMPLETED")
                .externalReference("OB-99")
                .sessionId("000013111")
                .feeMinor(1075L)
                .message("Settled")
                .build());

        TransferResponse res = transferService.executeTransfer(customer, req, null);

        assertThat(res.status()).isEqualTo("COMPLETED");
        assertThat(res.feeMinor()).isEqualTo(1075L);
        assertThat(account.getAvailableBalance()).isEqualTo(1_000_000L - 201_075L);
        assertThat(account.getLedgerBalance()).isEqualTo(1_000_000L - 201_075L);
        verify(externalTransactionMappingRepository).save(any());
        verify(ledgerEntryRepository).save(any(LedgerEntry.class));
    }

    @Test
    @DisplayName("Should restore available balance when CBS throws exception")
    void shouldReverseBalanceOnCbsException() {
        TransferRequest req = TransferRequest.builder()
                .idempotencyKey("idem-fail")
                .destinationBankCode("058")
                .destinationAccountNumber("0123456789")
                .amountMinor(200_000L)
                .build();

        when(bankTransactionRepository.findByIdempotencyKey("idem-fail")).thenReturn(Optional.empty());
        when(pinService.isPinSet(customer.getIdentity())).thenReturn(true);
        when(pinCredentialRepository.findByIdentityId(1L)).thenReturn(Optional.of(PinCredential.builder().isSet(true).build()));
        when(accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(10L, "NGN")).thenReturn(Optional.of(account));
        when(accountRepository.findByIdWithLock(20L)).thenReturn(Optional.of(account));
        when(bankTransactionRepository.save(any(BankTransaction.class))).thenAnswer(inv -> inv.getArgument(0));
        when(coreBankingProvider.executeTransfer(any())).thenThrow(new BankingProviderException("CBS timeout"));

        assertThatThrownBy(() -> transferService.executeTransfer(customer, req, null))
                .isInstanceOf(BankingProviderException.class);

        assertThat(account.getAvailableBalance()).isEqualTo(1_000_000L);
        verify(ledgerEntryRepository, times(2)).save(any(LedgerEntry.class));
    }

    @Test
    @DisplayName("Should fail when available balance is less than amount plus NIP fee")
    void shouldRejectInsufficientBalance() {
        account.setAvailableBalance(100_000L);
        TransferRequest req = TransferRequest.builder()
                .idempotencyKey("idem-low")
                .destinationBankCode("058")
                .destinationAccountNumber("0123456789")
                .amountMinor(100_000L)
                .build();

        when(bankTransactionRepository.findByIdempotencyKey("idem-low")).thenReturn(Optional.empty());
        when(pinService.isPinSet(customer.getIdentity())).thenReturn(true);
        when(pinCredentialRepository.findByIdentityId(1L)).thenReturn(Optional.of(PinCredential.builder().isSet(true).build()));
        when(accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(10L, "NGN")).thenReturn(Optional.of(account));
        when(accountRepository.findByIdWithLock(20L)).thenReturn(Optional.of(account));

        assertThatThrownBy(() -> transferService.executeTransfer(customer, req, null))
                .isInstanceOf(InsufficientBalanceException.class);
    }
}
