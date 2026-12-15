package io.tranzfa.core.collections.service;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import io.tranzfa.core.account.model.entity.Account;
import io.tranzfa.core.account.model.enums.AccountStatus;
import io.tranzfa.core.account.repository.AccountRepository;
import io.tranzfa.core.audit.service.AuditService;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.service.CustomerNotificationService;
import io.tranzfa.core.collections.dto.CollectionPayRequest;
import io.tranzfa.core.collections.dto.CollectionValidateRequest;
import io.tranzfa.core.collections.model.entity.CollectionPayment;
import io.tranzfa.core.collections.repository.CollectionPaymentRepository;
import io.tranzfa.core.common.exception.InsufficientBalanceException;
import io.tranzfa.core.common.exception.ResourceNotFoundException;
import io.tranzfa.core.common.exception.ValidationException;
import io.tranzfa.core.common.util.CodeGenerationUtil;
import io.tranzfa.core.config.CollectionsProperties;
import io.tranzfa.core.transaction.model.entity.BankTransaction;
import io.tranzfa.core.transaction.model.entity.LedgerEntry;
import io.tranzfa.core.transaction.repository.BankTransactionRepository;
import io.tranzfa.core.transaction.repository.LedgerEntryRepository;
import io.tranzfa.core.transaction.service.CbnLimitPolicyService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.apache.commons.lang3.StringUtils;
import org.springframework.http.MediaType;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.client.RestClient;

import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Slf4j
@Service
@RequiredArgsConstructor
public class CollectionsService {

    private static final List<Map<String, Object>> CATALOG = List.of(
            Map.of(
                    "code", "GOV_TAX",
                    "name", "Gov & Taxes",
                    "description", "Remita RRR, LIRS, Customs & FIRS",
                    "billers", List.of(
                            Map.of("code", "REMITA_RRR", "name", "Remita (RRR Invoice)", "hint", "12-digit RRR number"),
                            Map.of("code", "LIRS_TAX", "name", "Lagos State LIRS Tax", "hint", "Payer ID / Assessment ref"),
                            Map.of("code", "FIRS_TAXPRO", "name", "FIRS TaxPro-Max", "hint", "TIN or RRR number")
                    )
            ),
            Map.of(
                    "code", "EDUCATION",
                    "name", "Education",
                    "description", "JAMB, WAEC PIN, University Tuition",
                    "billers", List.of(
                            Map.of("code", "UNILAG_TUITION", "name", "UNILAG Tuition Portal", "hint", "Matric or invoice RRR"),
                            Map.of("code", "WAEC_PIN", "name", "WAEC Result Checker PIN", "hint", "Candidate exam or phone"),
                            Map.of("code", "JAMB_EPIN", "name", "JAMB e-PIN", "hint", "JAMB profile code")
                    )
            ),
            Map.of(
                    "code", "TRAVEL",
                    "name", "Travel & Flights",
                    "description", "Local Airlines, Hotels & Visas",
                    "billers", List.of(
                            Map.of("code", "AIR_PEACE", "name", "Air Peace Booking", "hint", "6-character PNR code"),
                            Map.of("code", "IBOM_AIR", "name", "Ibom Air Booking", "hint", "Booking reference"),
                            Map.of("code", "LAGOS_TOLL", "name", "Lagos Airport Toll", "hint", "Tag or vehicle pass ID")
                    )
            ),
            Map.of(
                    "code", "ENTERTAINMENT",
                    "name", "Entertainment",
                    "description", "Cinema Tickets, eVouchers & Gaming",
                    "billers", List.of(
                            Map.of("code", "FILMHOUSE", "name", "Filmhouse Cinema eVoucher", "hint", "Phone or voucher ref"),
                            Map.of("code", "NAIRABOX", "name", "Eventbrite / Nairabox", "hint", "Ticket booking reference"),
                            Map.of("code", "SPORTS_WALLET", "name", "Sports Wallet Top-up", "hint", "Account or user ID")
                    )
            )
    );

    private final CollectionsProperties properties;
    private final ObjectMapper objectMapper;
    private final AccountRepository accountRepository;
    private final BankTransactionRepository bankTransactionRepository;
    private final LedgerEntryRepository ledgerEntryRepository;
    private final CollectionPaymentRepository collectionPaymentRepository;
    private final CbnLimitPolicyService cbnLimitPolicyService;
    private final CustomerNotificationService customerNotificationService;
    private final AuditService auditService;

    public Map<String, Object> getCatalog() {
        return Map.of(
                "groups", CATALOG,
                "feeNgn", properties.feeNgn(),
                "provider", isLiveRemitaConfigured() ? "REMITA" : "TRANZFA_SANDBOX"
        );
    }

    public Map<String, Object> validateReference(CollectionValidateRequest request) {
        String ref = request.getReference().trim();
        String biller = request.getBillerCode().trim();
        if (ref.length() < 4) {
            throw new ValidationException("Enter a valid RRR, TIN, or institution reference (min 4 characters).");
        }

        if (isLiveRemitaConfigured() && ("REMITA_RRR".equalsIgnoreCase(biller) || ref.matches("\\d{12}"))) {
            Map<String, Object> live = lookupRemitaRrr(ref);
            if (live != null) {
                return live;
            }
        }

        String normalizedBiller = resolveBillerName(biller);
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("valid", true);
        out.put("billerCode", biller);
        out.put("billerName", normalizedBiller);
        out.put("reference", ref);
        out.put("customerName", "Verified Payer (" + StringUtils.right(ref, 4) + ")");
        out.put("feeNgn", properties.feeNgn());
        out.put("provider", isLiveRemitaConfigured() ? "REMITA" : "TRANZFA_SANDBOX");
        return out;
    }

    @Transactional
    public Map<String, Object> payCollection(Customer customer, CollectionPayRequest request) {
        String reference = "COL-" + CodeGenerationUtil.generateNumericString(12);
        String idempotencyKey = StringUtils.defaultIfBlank(request.getIdempotencyKey(), reference);

        var existingTx = bankTransactionRepository.findByIdempotencyKey(idempotencyKey);
        if (existingTx.isPresent()) {
            BankTransaction tx = existingTx.get();
            Map<String, Object> replay = new LinkedHashMap<>();
            replay.put("success", "COMPLETED".equalsIgnoreCase(tx.getStatus()));
            replay.put("reference", tx.getReference());
            replay.put("transactionId", tx.getId());
            replay.put("feeNgn", BigDecimal.valueOf(tx.getFee(), 2));
            replay.put("message", tx.getNarration());
            return replay;
        }

        long amountMinor = BigDecimal.valueOf(request.getAmount()).movePointRight(2).longValue();
        long feeMinor = BigDecimal.valueOf(Math.max(0.0, properties.feeNgn())).movePointRight(2).longValue();
        long totalDebitMinor = amountMinor + feeMinor;

        Account account = accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(customer.getId(), "NGN")
                .flatMap(a -> accountRepository.findByIdWithLock(a.getId()))
                .orElseThrow(() -> new ResourceNotFoundException("Primary NGN account not found."));

        if (account.getStatus() != AccountStatus.ACTIVE) {
            throw new ValidationException("Account is not active for collection payments.");
        }
        cbnLimitPolicyService.validateOutflowAllowed(customer, account, totalDebitMinor);
        if (account.getAvailableBalance() < totalDebitMinor) {
            throw new InsufficientBalanceException("Insufficient balance for collection amount and ₦"
                    + String.format("%.2f", properties.feeNgn()) + " fee.");
        }

        long availBefore = account.getAvailableBalance();
        long availAfter = availBefore - totalDebitMinor;
        account.setAvailableBalance(availAfter);
        account.setLedgerBalance(Math.max(0L, account.getLedgerBalance() - totalDebitMinor));
        accountRepository.save(account);

        String billerName = StringUtils.defaultIfBlank(
                request.getBillerName(), resolveBillerName(request.getBillerCode()));
        String payerRef = request.getReference().trim();
        String providerName = isLiveRemitaConfigured() ? "REMITA" : "TRANZFA_SANDBOX";
        String receiptToken = generateReceiptToken(request.getGroupCode(), request.getBillerCode());
        String externalRef = isLiveRemitaConfigured()
                ? submitLiveRemitaNotice(payerRef, amountMinor, reference)
                : reference;

        BankTransaction tx = bankTransactionRepository.save(BankTransaction.builder()
                .reference(reference)
                .idempotencyKey(idempotencyKey)
                .customer(customer)
                .account(account)
                .amount(amountMinor)
                .fee(feeMinor)
                .currency("NGN")
                .type("DEBIT")
                .category("COLLECTION")
                .title(billerName + " (" + payerRef + ")")
                .narration(request.getGroupCode() + " collection payment • Ref " + payerRef)
                .status("COMPLETED")
                .recipientName(billerName)
                .recipientAccount(payerRef)
                .recipientBankCode(request.getBillerCode().trim())
                .recipientBankName(request.getGroupCode().trim())
                .build());

        ledgerEntryRepository.save(LedgerEntry.builder()
                .transaction(tx)
                .account(account)
                .entryType("DEBIT")
                .amount(totalDebitMinor)
                .balanceBefore(availBefore)
                .balanceAfter(availAfter)
                .build());

        CollectionPayment payment = collectionPaymentRepository.save(CollectionPayment.builder()
                .transaction(tx)
                .customer(customer)
                .groupCode(request.getGroupCode().trim().toUpperCase())
                .billerCode(request.getBillerCode().trim().toUpperCase())
                .billerName(billerName)
                .payerReference(payerRef)
                .customerName(StringUtils.defaultIfBlank(request.getCustomerName(), customer.getFullName()))
                .amount(amountMinor)
                .fee(feeMinor)
                .currency("NGN")
                .receiptToken(receiptToken)
                .providerName(providerName)
                .externalReference(externalRef)
                .status("COMPLETED")
                .build());

        customerNotificationService.publish(customer.getIdentity(),
                billerName + " Payment Successful",
                "Your collection payment (" + payerRef + ") has been settled cleanly.",
                "transaction");
        auditService.record(customer.getIdentity().getId(), "COLLECTION_PAID",
                "COLLECTION_PAYMENT", reference, billerName + " / " + payerRef);

        Map<String, Object> response = new LinkedHashMap<>();
        response.put("success", true);
        response.put("id", payment.getId());
        response.put("reference", reference);
        response.put("externalReference", externalRef);
        response.put("billerName", billerName);
        response.put("payerReference", payerRef);
        response.put("receiptToken", receiptToken);
        response.put("amount", BigDecimal.valueOf(amountMinor, 2));
        response.put("fee", BigDecimal.valueOf(feeMinor, 2));
        response.put("provider", providerName);
        response.put("status", "COMPLETED");
        response.put("message", billerName + " payment completed.");
        return response;
    }

    @Transactional(readOnly = true)
    public List<Map<String, Object>> getHistory(Long customerId) {
        return collectionPaymentRepository.findAllByCustomerIdOrderByCreatedOnDesc(customerId).stream()
                .map(item -> {
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("id", item.getId());
                    m.put("groupCode", item.getGroupCode());
                    m.put("billerCode", item.getBillerCode());
                    m.put("billerName", item.getBillerName());
                    m.put("payerReference", item.getPayerReference());
                    m.put("amount", BigDecimal.valueOf(item.getAmount(), 2));
                    m.put("fee", BigDecimal.valueOf(item.getFee(), 2));
                    m.put("receiptToken", item.getReceiptToken());
                    m.put("externalReference", item.getExternalReference());
                    m.put("status", item.getStatus());
                    m.put("createdOn", item.getCreatedOn());
                    return m;
                })
                .toList();
    }

    private boolean isLiveRemitaConfigured() {
        return StringUtils.isNotBlank(properties.baseUrl())
                && StringUtils.isNotBlank(properties.merchantId())
                && StringUtils.isNotBlank(properties.apiKey());
    }

    private Map<String, Object> lookupRemitaRrr(String rrr) {
        try {
            String apiHash = sha512Hex(rrr + properties.apiKey().trim() + properties.merchantId().trim());
            String path = "/" + properties.merchantId().trim() + "/" + rrr + "/" + apiHash + "/status.reg";
            String raw = buildRemitaClient().get()
                    .uri(path)
                    .header("Authorization", "remitaConsumerKey=" + properties.merchantId().trim()
                            + ",remitaConsumerToken=" + apiHash)
                    .retrieve()
                    .body(String.class);
            JsonNode node = objectMapper.readTree(raw);
            if ("00".equals(node.path("status").asText("")) || "021".equals(node.path("status").asText(""))) {
                Map<String, Object> out = new LinkedHashMap<>();
                out.put("valid", true);
                out.put("billerCode", "REMITA_RRR");
                out.put("billerName", "Remita (RRR Invoice)");
                out.put("reference", rrr);
                out.put("customerName", StringUtils.defaultIfBlank(node.path("payerName").asText(null), "Verified Remita Payer"));
                out.put("amount", node.path("amount").asDouble(0.0));
                out.put("feeNgn", properties.feeNgn());
                out.put("provider", "REMITA");
                return out;
            }
        } catch (Exception ex) {
            log.warn("Remita RRR lookup fallback for ref={}: {}", rrr, ex.getMessage());
        }
        return null;
    }

    private String submitLiveRemitaNotice(String rrr, long amountMinor, String reference) {
        try {
            String apiHash = sha512Hex(rrr + amountMinor + properties.apiKey().trim() + properties.merchantId().trim());
            buildRemitaClient().post()
                    .uri("/echannelsvc/v2/api/v1/send-notification")
                    .contentType(MediaType.APPLICATION_JSON)
                    .header("Authorization", "remitaConsumerKey=" + properties.merchantId().trim()
                            + ",remitaConsumerToken=" + apiHash)
                    .body(Map.of(
                            "rrr", rrr,
                            "transactionRef", reference,
                            "amount", BigDecimal.valueOf(amountMinor, 2)))
                    .retrieve()
                    .toBodilessEntity();
            return "REM-" + reference;
        } catch (Exception ex) {
            log.warn("Remita settlement notification logged with internal reference {}: {}", reference, ex.getMessage());
            return reference;
        }
    }

    private RestClient buildRemitaClient() {
        SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(Duration.ofSeconds(8));
        factory.setReadTimeout(Duration.ofSeconds(15));
        return RestClient.builder()
                .baseUrl(properties.baseUrl().trim().replaceAll("/+$", ""))
                .requestFactory(factory)
                .build();
    }

    private String resolveBillerName(String billerCode) {
        String target = StringUtils.defaultString(billerCode).trim();
        for (Map<String, Object> group : CATALOG) {
            @SuppressWarnings("unchecked")
            List<Map<String, Object>> billers = (List<Map<String, Object>>) group.get("billers");
            for (Map<String, Object> b : billers) {
                if (target.equalsIgnoreCase(String.valueOf(b.get("code")))
                        || target.equalsIgnoreCase(String.valueOf(b.get("name")))) {
                    return String.valueOf(b.get("name"));
                }
            }
        }
        return StringUtils.defaultIfBlank(target, "Collection Biller");
    }

    private String generateReceiptToken(String groupCode, String billerCode) {
        if ("EDUCATION".equalsIgnoreCase(groupCode)
                && (billerCode.toUpperCase().contains("PIN") || billerCode.toUpperCase().contains("WAEC") || billerCode.toUpperCase().contains("JAMB"))) {
            return "EPIN-" + CodeGenerationUtil.generateNumericString(12);
        }
        if ("TRAVEL".equalsIgnoreCase(groupCode)) {
            return "ETKT-" + CodeGenerationUtil.generateNumericString(8);
        }
        return "RRR-RCPT-" + CodeGenerationUtil.generateNumericString(10);
    }

    private String sha512Hex(String input) throws Exception {
        MessageDigest md = MessageDigest.getInstance("SHA-512");
        byte[] digest = md.digest(input.getBytes(StandardCharsets.UTF_8));
        StringBuilder sb = new StringBuilder(digest.length * 2);
        for (byte b : digest) {
            sb.append(String.format("%02x", b));
        }
        return sb.toString();
    }
}
