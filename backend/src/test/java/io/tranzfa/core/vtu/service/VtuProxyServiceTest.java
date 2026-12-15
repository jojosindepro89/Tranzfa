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
import io.tranzfa.core.config.VtuProperties;
import io.tranzfa.core.transaction.model.entity.BankTransaction;
import io.tranzfa.core.transaction.model.entity.LedgerEntry;
import io.tranzfa.core.transaction.repository.BankTransactionRepository;
import io.tranzfa.core.transaction.repository.LedgerEntryRepository;
import io.tranzfa.core.transaction.service.CbnLimitPolicyService;
import io.tranzfa.core.vtu.dto.VtuPurchaseRequest;
import io.tranzfa.core.vtu.dto.VtuVerifyRequest;
import io.tranzfa.core.vtu.model.entity.BillPayment;
import io.tranzfa.core.vtu.repository.BillPaymentRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.core.env.Environment;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;

import java.util.List;
import java.util.Map;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.matchesPattern;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.header;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.jsonPath;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withServerError;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withStatus;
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
        RestClient.Builder builder = RestClient.builder().baseUrl("https://sandbox.vtu.ng/v1");
        mockServer = MockRestServiceServer.bindTo(builder).build();
        VtuProperties props = new VtuProperties(
                "vtung",
                "https://sandbox.vtu.ng/v1",
                "vtu_sk_test_mock_secret",
                "vtu_pk_test_mock_public");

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
    @DisplayName("Should purchase electricity via VTU.ng, deduct balance, and return electricity_token")
    void shouldPurchaseElectricityAndReturnToken() {
        mockServer.expect(requestTo("https://sandbox.vtu.ng/v1/bills/electricity"))
                .andExpect(header("Authorization", "Bearer vtu_sk_test_mock_secret"))
                .andExpect(header("Idempotency-Key", matchesPattern("^[0-9a-f-]{36}$")))
                .andExpect(jsonPath("$.disco_slug").value("ikedc"))
                .andExpect(jsonPath("$.meter_type").value("prepaid"))
                .andRespond(withStatus(HttpStatus.CREATED).contentType(MediaType.APPLICATION_JSON).body("""
                        {
                          "message": "Your electricity token has been generated.",
                          "transaction": {
                            "id": "uuid-tx-1",
                            "reference": "SBX-EL-99",
                            "status": {"value": "completed", "is_final": true},
                            "metadata": {"electricity_token": "1234-5678-9012-3456-7890", "electricity_units": "45.0"}
                          }
                        }
                        """));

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
                .accountNumber("12345671234")
                .meterType("prepaid")
                .amount(1000.0)
                .phone("08012345678")
                .idempotencyKey("vtu-idem-1")
                .build();

        Map<String, Object> result = vtuProxyService.purchase(customer, req);

        assertThat(result.get("success")).isEqualTo(true);
        assertThat(result.get("reference")).isEqualTo("SBX-EL-99");
        assertThat(result.get("token")).isEqualTo("1234-5678-9012-3456-7890");
        assertThat(account.getAvailableBalance()).isEqualTo(400_000L);
        mockServer.verify();
    }

    @Test
    @DisplayName("Should purchase airtime via VTU.ng normalizing 9mobile to t2mobile and marking ported mismatches")
    void shouldPurchaseAirtimeWithNormalizedSlug() {
        mockServer.expect(requestTo("https://sandbox.vtu.ng/v1/bills/airtime"))
                .andExpect(jsonPath("$.network").value("t2mobile"))
                .andExpect(jsonPath("$.phone").value("08031234567"))
                .andExpect(jsonPath("$.ported").value(true))
                .andRespond(withStatus(HttpStatus.CREATED).contentType(MediaType.APPLICATION_JSON).body("""
                        {
                          "message": "Your airtime purchase is being processed.",
                          "transaction": {
                            "id": "uuid-tx-2",
                            "reference": "SBX-AIR-22",
                            "status": {"value": "processing", "is_final": false},
                            "metadata": {"bill_type": "Airtime"}
                          }
                        }
                        """));

        when(bankTransactionRepository.findByIdempotencyKey("vtu-idem-2")).thenReturn(Optional.empty());
        when(accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(10L, "NGN")).thenReturn(Optional.of(account));
        when(accountRepository.findByIdWithLock(20L)).thenReturn(Optional.of(account));
        when(bankTransactionRepository.save(any(BankTransaction.class))).thenAnswer(inv -> {
            BankTransaction tx = inv.getArgument(0);
            tx.setId(57L);
            return tx;
        });
        when(billPaymentRepository.save(any(BillPayment.class))).thenAnswer(inv -> inv.getArgument(0));

        VtuPurchaseRequest req = VtuPurchaseRequest.builder()
                .category("airtime")
                .serviceCode("9mobile")
                .phone("08031234567")
                .amount(500.0)
                .idempotencyKey("vtu-idem-2")
                .build();

        Map<String, Object> result = vtuProxyService.purchase(customer, req);

        assertThat(result.get("success")).isEqualTo(true);
        assertThat(result.get("reference")).isEqualTo("SBX-AIR-22");
        assertThat(account.getAvailableBalance()).isEqualTo(450_000L);
        mockServer.verify();
    }

    @Test
    @DisplayName("Should refund balance automatically if VTU.ng bill purchase fails upstream")
    void shouldRefundOnVtuFailure() {
        mockServer.expect(requestTo("https://sandbox.vtu.ng/v1/bills/airtime"))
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
                .phone("08031234567")
                .amount(500.0)
                .idempotencyKey("vtu-idem-fail")
                .build();

        Map<String, Object> result = vtuProxyService.purchase(customer, req);

        assertThat(result.get("success")).isEqualTo(false);
        assertThat(account.getAvailableBalance()).isEqualTo(500_000L);
        verify(ledgerEntryRepository, times(2)).save(any(LedgerEntry.class));
        mockServer.verify();
    }

    @Test
    @DisplayName("Should fall back to standard VTU.ng providers if /bills/catalog returns 403 invalid_scope")
    @SuppressWarnings("unchecked")
    void shouldFallbackWhenBillsReadScopeMissing() {
        mockServer.expect(requestTo("https://sandbox.vtu.ng/v1/bills/catalog?type=airtime"))
                .andRespond(withStatus(HttpStatus.FORBIDDEN).contentType(MediaType.APPLICATION_JSON).body("""
                        {"error":{"code":"invalid_scope","message":"This API key does not have the bills:read scope."}}
                        """));

        Map<String, Object> result = vtuProxyService.fetchProviders("airtime");
        List<Map<String, Object>> providers = (List<Map<String, Object>>) result.get("providers");

        assertThat(providers).extracting(p -> (String) p.get("code"))
                .containsExactly("mtn", "glo", "airtel", "t2mobile");
        mockServer.verify();
    }

    @Test
    @DisplayName("Should verify electricity meter via VTU.ng POST /bills/electricity/verify-meter")
    void shouldVerifyMeterViaVtuNg() {
        mockServer.expect(requestTo("https://sandbox.vtu.ng/v1/bills/electricity/verify-meter"))
                .andExpect(jsonPath("$.disco_slug").value("ikedc"))
                .andExpect(jsonPath("$.meter_number").value("12345671234"))
                .andExpect(jsonPath("$.meter_type").value("prepaid"))
                .andRespond(withSuccess("""
                        {
                          "message": "Meter verified successfully.",
                          "verification": {
                            "customer_name": "ENGR JOHN DOE",
                            "meter_number": "12345671234",
                            "meter_type": "prepaid"
                          }
                        }
                        """, MediaType.APPLICATION_JSON));

        VtuVerifyRequest req = VtuVerifyRequest.builder()
                .serviceCode("ikedc")
                .accountNumber("12345671234")
                .type("prepaid")
                .build();

        Map<String, Object> res = vtuProxyService.verifyCustomer(req);

        assertThat(res.get("isValid")).isEqualTo(true);
        assertThat(res.get("customerName")).isEqualTo("ENGR JOHN DOE");
        mockServer.verify();
    }
}
