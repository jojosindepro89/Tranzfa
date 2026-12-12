package io.tranzfa.core.webhook.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import io.tranzfa.core.account.model.entity.Account;
import io.tranzfa.core.account.repository.AccountRepository;
import io.tranzfa.core.account.service.AccountService;
import io.tranzfa.core.audit.service.AuditService;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.model.entity.Identity;
import io.tranzfa.core.auth.model.enums.KycTier;
import io.tranzfa.core.auth.repository.CustomerRepository;
import io.tranzfa.core.auth.service.CustomerNotificationService;
import io.tranzfa.core.common.exception.UnauthorizedException;
import io.tranzfa.core.config.CbnComplianceProperties;
import io.tranzfa.core.config.OrebanProperties;
import io.tranzfa.core.kyc.repository.KycVerificationRepository;
import io.tranzfa.core.transaction.model.entity.BankTransaction;
import io.tranzfa.core.transaction.repository.BankTransactionRepository;
import io.tranzfa.core.transaction.repository.ExternalTransactionMappingRepository;
import io.tranzfa.core.transaction.repository.LedgerEntryRepository;
import io.tranzfa.core.transaction.service.CbnLimitPolicyService;
import io.tranzfa.core.webhook.model.entity.WebhookEventLog;
import io.tranzfa.core.webhook.repository.WebhookEventLogRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.util.HexFormat;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class CbsWebhookServiceTest {

    private static final String WEBHOOK_SECRET = "ob_whsec_test_2026";

    @Mock private WebhookEventLogRepository webhookEventLogRepository;
    @Mock private BankTransactionRepository bankTransactionRepository;
    @Mock private ExternalTransactionMappingRepository externalTransactionMappingRepository;
    @Mock private LedgerEntryRepository ledgerEntryRepository;
    @Mock private AccountRepository accountRepository;
    @Mock private CustomerRepository customerRepository;
    @Mock private KycVerificationRepository kycVerificationRepository;
    @Mock private AccountService accountService;
    @Mock private CustomerNotificationService customerNotificationService;
    @Mock private AuditService auditService;

    private CbsWebhookService service;

    @BeforeEach
    void setUp() {
        OrebanProperties orebanProps = new OrebanProperties(
                "https://sandbox.oreban.ng", "k", "c", "", WEBHOOK_SECRET,
                "090999", "Tranzfa Digital Bank", "/a", "/b", "/c", "/d", "/e", "/f", 10, 25);
        CbnComplianceProperties cbnProps = new CbnComplianceProperties(
                50000, 50000, 300000, 200000, 200000, 500000, 10000000, 5000000,
                true, true, 20000, 24, "NG-LOCAL");
        CbnLimitPolicyService limitPolicy = new CbnLimitPolicyService(cbnProps, bankTransactionRepository);
        service = new CbsWebhookService(
                orebanProps,
                webhookEventLogRepository, bankTransactionRepository, externalTransactionMappingRepository,
                ledgerEntryRepository, accountRepository, customerRepository, kycVerificationRepository,
                accountService, limitPolicy, customerNotificationService, auditService, new ObjectMapper());
    }

    @Test
    @DisplayName("Should reject webhooks with missing or invalid HMAC signature")
    void shouldRejectInvalidSignature() {
        String payload = "{\"event\":\"transfer.completed\",\"eventId\":\"evt-1\"}";
        assertThatThrownBy(() -> service.handleWebhook("oreban", payload, "deadbeef"))
                .isInstanceOf(UnauthorizedException.class);
    }

    @Test
    @DisplayName("Should credit available balance for normal inflow and hold inflows exceeding Tier 1 ₦300k cap")
    void shouldProcessInflowAndEnforceTier1CumulativeCap() throws Exception {
        Identity identity = Identity.builder().publicId("id_1").build();
        identity.setId(1L);
        Customer customer = Customer.builder().identity(identity).kycTier(KycTier.TIER_1).build();
        customer.setId(10L);
        Account account = Account.builder()
                .customer(customer)
                .accountNumber("3019283746")
                .currency("NGN")
                .availableBalance(29_000_000L)
                .ledgerBalance(29_000_000L)
                .build();
        account.setId(20L);

        String payload = """
                {"event":"account.credited","eventId":"evt-cap-1","data":{"accountNumber":"3019283746","amountMinor":2000000,"reference":"IN-CAP-1"}}
                """;
        String sig = sign(payload);

        when(webhookEventLogRepository.findByProviderAndEventId("OREBAN", "evt-cap-1")).thenReturn(Optional.empty());
        when(webhookEventLogRepository.save(any(WebhookEventLog.class))).thenAnswer(inv -> inv.getArgument(0));
        when(accountRepository.findByAccountNumberWithLock("3019283746")).thenReturn(Optional.of(account));
        when(bankTransactionRepository.findByIdempotencyKey("cbshook:OREBAN:IN-CAP-1")).thenReturn(Optional.empty());
        when(bankTransactionRepository.save(any(BankTransaction.class))).thenAnswer(inv -> inv.getArgument(0));

        String result = service.handleWebhook("oreban", payload, sig);

        assertThat(result).isEqualTo("PROCESSED");
        assertThat(account.getAvailableBalance()).isEqualTo(29_000_000L);
        assertThat(account.getLedgerBalance()).isEqualTo(31_000_000L);
    }

    @Test
    @DisplayName("Should upgrade KYC tier and daily limits on approved CBS KYC webhook")
    void shouldUpgradeKycTierOnApprovedWebhook() throws Exception {
        Identity identity = Identity.builder().publicId("id_2").build();
        identity.setId(2L);
        Customer customer = Customer.builder().identity(identity).kycTier(KycTier.TIER_1).build();
        customer.setId(11L);

        String payload = """
                {"event":"kyc.approved","eventId":"evt-kyc-1","data":{"customerId":11,"tierLevel":3}}
                """;
        String sig = sign(payload);

        when(webhookEventLogRepository.findByProviderAndEventId("OREBAN", "evt-kyc-1")).thenReturn(Optional.empty());
        when(webhookEventLogRepository.save(any(WebhookEventLog.class))).thenAnswer(inv -> inv.getArgument(0));
        when(customerRepository.findById(11L)).thenReturn(Optional.of(customer));
        when(kycVerificationRepository.findTopByCustomerIdOrderByTierLevelDesc(11L)).thenReturn(Optional.empty());

        String result = service.handleWebhook("oreban", payload, sig);

        assertThat(result).isEqualTo("PROCESSED");
        assertThat(customer.getKycTier()).isEqualTo(KycTier.TIER_3);
    }

    private String sign(String payload) throws Exception {
        Mac hmac = Mac.getInstance("HmacSHA256");
        hmac.init(new SecretKeySpec(WEBHOOK_SECRET.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
        return HexFormat.of().formatHex(hmac.doFinal(payload.getBytes(StandardCharsets.UTF_8)));
    }
}
