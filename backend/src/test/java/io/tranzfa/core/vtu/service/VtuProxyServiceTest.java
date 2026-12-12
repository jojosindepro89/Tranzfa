package io.tranzfa.core.vtu.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import io.tranzfa.core.account.model.entity.Account;
import io.tranzfa.core.account.model.enums.AccountStatus;
import io.tranzfa.core.account.repository.AccountRepository;
import io.tranzfa.core.audit.service.AuditService;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.model.entity.Identity;
import io.tranzfa.core.auth.model.enums.KycTier;
import io.tranzfa.core.auth.service.CustomerNotificationService;
import io.tranzfa.core.config.PairgateProperties;
import io.tranzfa.core.transaction.model.entity.BankTransaction;
import io.tranzfa.core.transaction.model.entity.LedgerEntry;
import io.tranzfa.core.transaction.repository.BankTransactionRepository;
import io.tranzfa.core.transaction.repository.LedgerEntryRepository;
import io.tranzfa.core.transaction.service.CbnLimitPolicyService;
import io.tranzfa.core.vtu.dto.VtuPurchaseRequest;
import io.tranzfa.core.vtu.model.entity.BillPayment;
import io.tranzfa.core.vtu.repository.BillPaymentRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.core.env.Environment;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;

import java.util.Map;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withServerError;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;

@ExtendWith(MockitoExtension.class)
class VtuProxyServiceTest {

    @Mock private AccountRepository accountRepository;
    @Mock private BankTransactionRepository bankTransactionRepository;
    @Mock private LedgerEntryRepository ledgerEntryRepository;
    @Mock private BillPaymentRepository billPaymentRepository;
    @Mock private CbnLimitPolicyService cbnLimitPolicyService;
    @Mock private CustomerNotificationService customerNotificationService;
    @Mock private AuditService auditService;
    @Mock private Environment environment;

    private MockRestServiceServer mockServer;
    private VtuProxyService vtuProxyService;
    private Customer customer;
    private Account account;

    @BeforeEach
    void setUp() {
        RestClient.Builder builder = RestClient.builder().baseUrl("https://pairgate.com/api/v1");
        mockServer = MockRestServiceServer.bindTo(builder).build();
        PairgateProperties props = new PairgateProperties("https://pairgate.com/api/v1", "pg_live_key", false);

        vtuProxyService = new VtuProxyService(
                props, builder.build(), new ObjectMapper(),
                accountRepository, bankTransactionRepository, ledgerEntryRepository, billPaymentRepository,
                cbnLimitPolicyService, customerNotificationService, auditService, environment);

        Identity identity = Identity.builder().publicId("id_1").build();
        identity.setId(1L);
        customer = Customer.builder().identity(identity).kycTier(KycTier.TIER_2).build();
        customer.setId(10L);
        account = Account.builder()
                .customer(customer)
                .accountNumber("3019283746")
                .currency("NGN")
                .status(AccountStatus.ACTIVE)
                .availableBalance(500_000L)
                .ledgerBalance(500_000L)
                .build();
        account.setId(20L);
    }

    @Test
    @DisplayName("Should purchase electricity via Pairgate, deduct balance, and return token")
    void shouldPurchaseElectricityAndReturnToken() {
        mockServer.expect(requestTo("https://pairgate.com/api/v1/electricity/purchase"))
                .andRespond(withSuccess("""
                        {"code":200,"status":"success","message":"Purchased","data":{"reference":"PG-99","token":"1234-5678-9012-3456-7890"}}
                        """, MediaType.APPLICATION_JSON));

        when(bankTransactionRepository.findByIdempotencyKey("vtu-idem-1")).thenReturn(Optional.empty());
        when(accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(10L, "NGN")).thenReturn(Optional.of(account));
        when(accountRepository.findByIdWithLock(20L)).thenReturn(Optional.of(account));
        when(bankTransactionRepository.save(any(BankTransaction.class))).thenAnswer(inv -> {
            BankTransaction tx = inv.getArgument(0);
            tx.setId(55L);
            return tx;
        });
        when(billPaymentRepository.save(any(BillPayment.class))).thenAnswer(inv -> inv.getArgument(0));

        VtuPurchaseRequest req = VtuPurchaseRequest.builder()
                .category("electricity")
                .serviceCode("ikeja-electric")
                .accountNumber("45019283741")
                .meterType("prepaid")
                .amount(1000.0)
                .phone("08012345678")
                .idempotencyKey("vtu-idem-1")
                .build();

        Map<String, Object> result = vtuProxyService.purchase(customer, req);

        assertThat(result.get("success")).isEqualTo(true);
        assertThat(result.get("token")).isEqualTo("1234-5678-9012-3456-7890");
        assertThat(account.getAvailableBalance()).isEqualTo(400_000L);
        mockServer.verify();
    }

    @Test
    @DisplayName("Should refund balance automatically if Pairgate bill purchase fails upstream")
    void shouldRefundOnPairgateFailure() {
        mockServer.expect(requestTo("https://pairgate.com/api/v1/airtime/purchase"))
                .andRespond(withServerError());

        when(bankTransactionRepository.findByIdempotencyKey("vtu-idem-fail")).thenReturn(Optional.empty());
        when(accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(10L, "NGN")).thenReturn(Optional.of(account));
        when(accountRepository.findByIdWithLock(20L)).thenReturn(Optional.of(account));
        when(bankTransactionRepository.save(any(BankTransaction.class))).thenAnswer(inv -> {
            BankTransaction tx = inv.getArgument(0);
            tx.setId(56L);
            return tx;
        });
        when(billPaymentRepository.save(any(BillPayment.class))).thenAnswer(inv -> inv.getArgument(0));

        VtuPurchaseRequest req = VtuPurchaseRequest.builder()
                .category("airtime")
                .serviceCode("mtn")
                .phone("08012345678")
                .amount(500.0)
                .idempotencyKey("vtu-idem-fail")
                .build();

        Map<String, Object> result = vtuProxyService.purchase(customer, req);

        assertThat(result.get("success")).isEqualTo(false);
        assertThat(account.getAvailableBalance()).isEqualTo(500_000L);
        verify(ledgerEntryRepository, times(2)).save(any(LedgerEntry.class));
        mockServer.verify();
    }
}
