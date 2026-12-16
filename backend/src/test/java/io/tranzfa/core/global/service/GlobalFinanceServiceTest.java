package io.tranzfa.core.global.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import io.tranzfa.core.account.model.entity.Account;
import io.tranzfa.core.account.model.enums.AccountStatus;
import io.tranzfa.core.account.model.enums.AccountType;
import io.tranzfa.core.account.repository.AccountRepository;
import io.tranzfa.core.audit.service.AuditService;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.model.entity.Identity;
import io.tranzfa.core.auth.service.CustomerNotificationService;
import io.tranzfa.core.auth.service.PinService;
import io.tranzfa.core.config.GlobalProperties;
import io.tranzfa.core.global.dto.FxConvertRequest;
import io.tranzfa.core.global.dto.FxQuoteRequest;
import io.tranzfa.core.global.dto.GlobalCardSpendRequest;
import io.tranzfa.core.global.dto.GlobalOfframpRequest;
import io.tranzfa.core.global.dto.GlobalTransferRequest;
import io.tranzfa.core.global.model.entity.CryptoDepositAddress;
import io.tranzfa.core.global.model.entity.FxQuote;
import io.tranzfa.core.global.model.entity.FxRate;
import io.tranzfa.core.global.model.entity.FxSwap;
import io.tranzfa.core.global.model.entity.GlobalTransfer;
import io.tranzfa.core.global.repository.CryptoDepositAddressRepository;
import io.tranzfa.core.global.repository.FxQuoteRepository;
import io.tranzfa.core.global.repository.FxRateRepository;
import io.tranzfa.core.global.repository.FxSwapRepository;
import io.tranzfa.core.global.repository.GlobalTransferRepository;
import io.tranzfa.core.transaction.model.entity.BankTransaction;
import io.tranzfa.core.transaction.repository.BankTransactionRepository;
import io.tranzfa.core.transaction.repository.LedgerEntryRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.Map;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class GlobalFinanceServiceTest {

    @Mock private AccountRepository accountRepository;
    @Mock private FxRateRepository fxRateRepository;
    @Mock private FxQuoteRepository fxQuoteRepository;
    @Mock private FxSwapRepository fxSwapRepository;
    @Mock private CryptoDepositAddressRepository depositAddressRepository;
    @Mock private GlobalTransferRepository globalTransferRepository;
    @Mock private BankTransactionRepository bankTransactionRepository;
    @Mock private LedgerEntryRepository ledgerEntryRepository;
    @Mock private PinService pinService;
    @Mock private CustomerNotificationService customerNotificationService;
    @Mock private AuditService auditService;

    private GlobalFinanceService service;
    private Customer customer;
    private Identity identity;
    private Account ngnAccount;
    private Account usdAccount;

    @BeforeEach
    void setUp() {
        GlobalProperties props = new GlobalProperties("tranzfa-ledger", "", "", 2.50, 0.10);
        service = new GlobalFinanceService(
                props, new ObjectMapper(), accountRepository, fxRateRepository, fxQuoteRepository,
                fxSwapRepository, depositAddressRepository, globalTransferRepository,
                bankTransactionRepository, ledgerEntryRepository, pinService,
                customerNotificationService, auditService);

        identity = Identity.builder().publicId("usr_glb_1").build();
        identity.setId(1L);
        customer = Customer.builder()
                .identity(identity)
                .firstName("Zainab")
                .lastName("Bello")
                .build();
        customer.setId(10L);

        ngnAccount = Account.builder()
                .customer(customer)
                .accountNumber("2011223344")
                .currency("NGN")
                .accountType(AccountType.SAVINGS)
                .status(AccountStatus.ACTIVE)
                .availableBalance(20_000_000L) // ₦200,000.00
                .ledgerBalance(20_000_000L)
                .build();
        ngnAccount.setId(21L);

        usdAccount = Account.builder()
                .customer(customer)
                .accountNumber("USD-1029384756")
                .currency("USD")
                .accountType(AccountType.WALLET)
                .status(AccountStatus.ACTIVE)
                .availableBalance(50_000L) // $500.00
                .ledgerBalance(50_000L)
                .build();
        usdAccount.setId(22L);
    }

    @Test
    @DisplayName("Should quote and execute NGN -> USD FX conversion with PIN and persist FxSwap")
    @SuppressWarnings("unchecked")
    void shouldQuoteAndConvertNgnToUsd() {
        when(fxRateRepository.findByPairIgnoreCaseAndIsActiveTrue("NGN_USD"))
                .thenReturn(Optional.of(FxRate.builder().pair("NGN_USD").rate(new BigDecimal("0.00067000")).build()));
        when(fxQuoteRepository.save(any(FxQuote.class))).thenAnswer(inv -> inv.getArgument(0));

        Map<String, Object> quoteRes = service.createQuote(customer, FxQuoteRequest.builder()
                .sourceCurrency("NGN")
                .destinationCurrency("USD")
                .amount(100000.0)
                .build());

        assertThat(quoteRes.get("success")).isEqualTo(true);
        Map<String, Object> q = (Map<String, Object>) quoteRes.get("quote");
        String quoteId = q.get("quoteId").toString();

        FxQuote persistedQuote = FxQuote.builder()
                .quoteId(quoteId)
                .customer(customer)
                .sourceCurrency("NGN")
                .destinationCurrency("USD")
                .sourceAmount(new BigDecimal("100000.000000"))
                .destinationAmount(new BigDecimal("66.83"))
                .exchangeRate(new BigDecimal("0.00067000"))
                .fee(new BigDecimal("250.0000"))
                .status("ACTIVE")
                .expiresAt(Instant.now().plusSeconds(55))
                .build();

        when(pinService.isPinSet(identity)).thenReturn(true);
        when(pinService.verifyPin(identity, "1234")).thenReturn(true);
        when(fxQuoteRepository.findByQuoteIdAndCustomerId(quoteId, 10L)).thenReturn(Optional.of(persistedQuote));
        when(accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(10L, "NGN")).thenReturn(Optional.of(ngnAccount));
        when(accountRepository.findByIdWithLock(21L)).thenReturn(Optional.of(ngnAccount));
        when(accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(10L, "USD")).thenReturn(Optional.of(usdAccount));
        when(accountRepository.findByIdWithLock(22L)).thenReturn(Optional.of(usdAccount));
        when(bankTransactionRepository.save(any(BankTransaction.class))).thenAnswer(inv -> {
            BankTransaction tx = inv.getArgument(0);
            tx.setId(501L);
            return tx;
        });

        Map<String, Object> convRes = service.executeConversion(customer, FxConvertRequest.builder()
                .quoteId(quoteId)
                .pin("1234")
                .build());

        assertThat(convRes.get("success")).isEqualTo(true);
        assertThat(ngnAccount.getAvailableBalance()).isEqualTo(10_000_000L);
        assertThat(usdAccount.getAvailableBalance()).isEqualTo(56_683L);
        verify(ledgerEntryRepository, times(2)).save(any());
        verify(fxSwapRepository).save(any(FxSwap.class));
    }

    @Test
    @DisplayName("Should execute USD wire transfer and generate persistent Solana USDC deposit address")
    void shouldExecuteWireAndGenerateDepositAddress() {
        when(accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(10L, "USD")).thenReturn(Optional.of(usdAccount));
        when(accountRepository.findByIdWithLock(22L)).thenReturn(Optional.of(usdAccount));
        when(bankTransactionRepository.save(any(BankTransaction.class))).thenAnswer(inv -> {
            BankTransaction tx = inv.getArgument(0);
            tx.setId(502L);
            return tx;
        });
        when(globalTransferRepository.save(any(GlobalTransfer.class))).thenAnswer(inv -> inv.getArgument(0));

        Map<String, Object> wire = service.executeGlobalTransfer(customer, GlobalTransferRequest.builder()
                .recipientType("BANK_WIRE")
                .recipient("Acme Corp")
                .currency("USD")
                .amount(100.0)
                .bankDetails(Map.of("account", "US99283712"))
                .build());

        assertThat(wire.get("success")).isEqualTo(true);
        assertThat(usdAccount.getAvailableBalance()).isEqualTo(39_750L); // $500 - $100 - $2.50 fee

        when(depositAddressRepository.findByCustomerIdAndAssetAndNetwork(10L, "USDC", "solana"))
                .thenReturn(Optional.empty());
        when(depositAddressRepository.save(any(CryptoDepositAddress.class))).thenAnswer(inv -> inv.getArgument(0));
        when(accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(10L, "USDC")).thenReturn(Optional.of(usdAccount));

        Map<String, Object> addr = service.getOrCreateDepositAddress(customer, "USDC", "solana");
        assertThat(addr.get("success")).isEqualTo(true);
        assertThat(addr.get("address").toString()).hasSizeGreaterThanOrEqualTo(32);
    }

    @Test
    @DisplayName("Should execute 1-tap USDC to Nigerian Bank off-ramp and authorize USD/USDC global card spend with cashback")
    void shouldExecuteOfframpAndGlobalCardSpendWithCashback() {
        Account usdcAccount = Account.builder()
                .customer(customer)
                .accountNumber("USDC-4455667788")
                .currency("USDC")
                .accountType(AccountType.WALLET)
                .status(AccountStatus.ACTIVE)
                .availableBalance(20_000L) // $200.00
                .ledgerBalance(20_000L)
                .build();
        usdcAccount.setId(23L);

        when(pinService.isPinSet(identity)).thenReturn(true);
        when(pinService.verifyPin(identity, "1234")).thenReturn(true);
        when(fxRateRepository.findByPairIgnoreCaseAndIsActiveTrue("USDC_NGN"))
                .thenReturn(Optional.of(FxRate.builder().pair("USDC_NGN").rate(new BigDecimal("1580.00")).build()));
        when(accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(10L, "USDC"))
                .thenReturn(Optional.of(usdcAccount));
        when(accountRepository.findByIdWithLock(23L)).thenReturn(Optional.of(usdcAccount));
        when(accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(10L, "NGN"))
                .thenReturn(Optional.of(ngnAccount));
        when(bankTransactionRepository.save(any(BankTransaction.class))).thenAnswer(inv -> {
            BankTransaction tx = inv.getArgument(0);
            tx.setId(601L);
            return tx;
        });

        Map<String, Object> offrampRes = service.executeNairaOfframp(customer, GlobalOfframpRequest.builder()
                .sourceAsset("USDC")
                .amount(50.0)
                .pin("1234")
                .settlementTarget("BANK")
                .destinationBankCode("058")
                .destinationBankName("Guaranty Trust Bank (GTBank)")
                .destinationAccountNumber("0123456789")
                .destinationAccountName("Zainab Bello")
                .build());

        assertThat(offrampRes.get("success")).isEqualTo(true);
        assertThat(offrampRes.get("reference").toString()).startsWith("OFR-");
        assertThat(offrampRes.get("settlementTarget")).isEqualTo("BANK");
        assertThat(offrampRes.get("destinationCurrency")).isEqualTo("NGN");
        assertThat(usdcAccount.getAvailableBalance()).isEqualTo(15_000L); // $150.00 remaining
        verify(fxSwapRepository).save(any(FxSwap.class));

        Map<String, Object> spendRes = service.authorizeCardSpend(customer, GlobalCardSpendRequest.builder()
                .merchantName("Cloudflare Pro")
                .amount(25.0)
                .fundingAsset("USDC")
                .pin("1234")
                .build());

        assertThat(spendRes.get("success")).isEqualTo(true);
        assertThat(spendRes.get("reference").toString()).startsWith("CRD-");
        assertThat(spendRes.get("cashbackEarned")).isEqualTo(0.50); // 2% of $25
        assertThat(spendRes.get("rewardPoints")).isEqualTo(250L);
        assertThat(usdcAccount.getAvailableBalance()).isEqualTo(12_500L); // $125.00 remaining
    }
}
