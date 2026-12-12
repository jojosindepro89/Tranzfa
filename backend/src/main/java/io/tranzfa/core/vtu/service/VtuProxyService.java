package io.tranzfa.core.vtu.service;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import io.tranzfa.core.account.model.entity.Account;
import io.tranzfa.core.account.model.enums.AccountStatus;
import io.tranzfa.core.account.repository.AccountRepository;
import io.tranzfa.core.audit.service.AuditService;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.service.CustomerNotificationService;
import io.tranzfa.core.common.exception.InsufficientBalanceException;
import io.tranzfa.core.common.exception.ResourceNotFoundException;
import io.tranzfa.core.common.exception.ValidationException;
import io.tranzfa.core.common.util.CodeGenerationUtil;
import io.tranzfa.core.config.PairgateProperties;
import io.tranzfa.core.transaction.model.entity.BankTransaction;
import io.tranzfa.core.transaction.model.entity.LedgerEntry;
import io.tranzfa.core.transaction.repository.BankTransactionRepository;
import io.tranzfa.core.transaction.repository.LedgerEntryRepository;
import io.tranzfa.core.transaction.service.CbnLimitPolicyService;
import io.tranzfa.core.vtu.dto.VtuPurchaseRequest;
import io.tranzfa.core.vtu.dto.VtuVerifyRequest;
import io.tranzfa.core.vtu.model.entity.BillPayment;
import io.tranzfa.core.vtu.repository.BillPaymentRepository;
import lombok.extern.slf4j.Slf4j;
import org.apache.commons.lang3.StringUtils;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.core.env.Environment;
import org.springframework.core.env.Profiles;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.client.RestClient;

import java.math.BigDecimal;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Slf4j
@Service
public class VtuProxyService {

    private static final TypeReference<Map<String, Object>> MAP_TYPE = new TypeReference<>() {};

    private final PairgateProperties pairgateProperties;
    private final RestClient pairgateRestClient;
    private final ObjectMapper objectMapper;
    private final AccountRepository accountRepository;
    private final BankTransactionRepository bankTransactionRepository;
    private final LedgerEntryRepository ledgerEntryRepository;
    private final BillPaymentRepository billPaymentRepository;
    private final CbnLimitPolicyService cbnLimitPolicyService;
    private final CustomerNotificationService customerNotificationService;
    private final AuditService auditService;
    private final Environment environment;

    public VtuProxyService(
            PairgateProperties pairgateProperties,
            @Qualifier("pairgateRestClient") RestClient pairgateRestClient,
            ObjectMapper objectMapper,
            AccountRepository accountRepository,
            BankTransactionRepository bankTransactionRepository,
            LedgerEntryRepository ledgerEntryRepository,
            BillPaymentRepository billPaymentRepository,
            CbnLimitPolicyService cbnLimitPolicyService,
            CustomerNotificationService customerNotificationService,
            AuditService auditService,
            Environment environment) {
        this.pairgateProperties = pairgateProperties;
        this.pairgateRestClient = pairgateRestClient;
        this.objectMapper = objectMapper;
        this.accountRepository = accountRepository;
        this.bankTransactionRepository = bankTransactionRepository;
        this.ledgerEntryRepository = ledgerEntryRepository;
        this.billPaymentRepository = billPaymentRepository;
        this.cbnLimitPolicyService = cbnLimitPolicyService;
        this.customerNotificationService = customerNotificationService;
        this.auditService = auditService;
        this.environment = environment;
    }

    public Map<String, Object> fetchProviders(String category) {
        String segment = toPairgateSegment(category);
        if (isLocalSimulatedMode()) {
            return Map.of("providers", defaultLocalProviders(category));
        }
        JsonNode root = pairgateGet("/providers/" + segment);
        JsonNode dataNode = extractListNode(root, "data", "providers", "items");
        List<Map<String, Object>> providers = new ArrayList<>();
        if (dataNode != null && dataNode.isArray()) {
            for (JsonNode item : dataNode) {
                providers.add(objectMapper.convertValue(item, MAP_TYPE));
            }
        }
        return Map.of("providers", providers);
    }

    public Map<String, Object> fetchPackages(String category, String providerCode) {
        if (isLocalSimulatedMode()) {
            return Map.of("packages", List.of());
        }
        String encodedProvider = URLEncoder.encode(providerCode.trim(), StandardCharsets.UTF_8);
        String path = "cabletv".equalsIgnoreCase(category) || "cable_tv".equalsIgnoreCase(category)
                ? "/cable-plans?provider_id=" + encodedProvider
                : "/data-plans?provider_id=" + encodedProvider;
        JsonNode root = pairgateGet(path);
        JsonNode dataNode = extractListNode(root, "packages", "plans", "data", "items");
        List<Map<String, Object>> packages = new ArrayList<>();
        if (dataNode != null && dataNode.isArray()) {
            for (JsonNode item : dataNode) {
                packages.add(objectMapper.convertValue(item, MAP_TYPE));
            }
        }
        return Map.of("packages", packages);
    }

    public Map<String, Object> verifyCustomer(VtuVerifyRequest request) {
        String normalizedType = request.getType().trim().toLowerCase();
        boolean isElectricity = "prepaid".equals(normalizedType) || "postpaid".equals(normalizedType);

        if (isLocalSimulatedMode()) {
            Map<String, Object> local = new LinkedHashMap<>();
            local.put("isValid", true);
            local.put("customerName", "Verified Utility Customer");
            local.put("meterType", request.getType());
            return local;
        }

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("provider_id", request.getServiceCode().trim());
        if (isElectricity) {
            payload.put("meter_number", request.getAccountNumber().trim());
            payload.put("meter_type", "postpaid".equals(normalizedType) ? 2 : 1);
        } else {
            payload.put("smartcard", request.getAccountNumber().trim());
        }

        JsonNode root = pairgatePost(isElectricity ? "/electricity/verify" : "/cable/verify", payload);
        boolean ok = root.path("code").asInt(0) == 200
                || "success".equalsIgnoreCase(root.path("status").asText(""));
        JsonNode data = root.has("data") && root.get("data").isObject() ? root.get("data") : root;
        String customerName = firstText(data, "customer_name", "customerName", "name");

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("isValid", ok && StringUtils.isNotBlank(customerName));
        res.put("customerName", StringUtils.defaultString(customerName));
        res.put("meterType", request.getType());
        if (!(ok && StringUtils.isNotBlank(customerName))) {
            res.put("errorMessage", StringUtils.defaultIfBlank(firstText(root, "message"), "Customer verification failed."));
        }
        return res;
    }

    @Transactional
    public Map<String, Object> purchase(Customer customer, VtuPurchaseRequest request) {
        String reference = "VTU-" + CodeGenerationUtil.generateNumericString(12);
        String idempotencyKey = StringUtils.defaultIfBlank(request.getIdempotencyKey(), reference);

        var existingTx = bankTransactionRepository.findByIdempotencyKey(idempotencyKey);
        if (existingTx.isPresent()) {
            BankTransaction tx = existingTx.get();
            Map<String, Object> replay = new LinkedHashMap<>();
            replay.put("success", "COMPLETED".equalsIgnoreCase(tx.getStatus()));
            replay.put("transactionId", String.valueOf(tx.getId()));
            replay.put("reference", tx.getReference());
            replay.put("message", tx.getNarration());
            return replay;
        }

        long amountMinor = BigDecimal.valueOf(request.getAmount()).movePointRight(2).longValue();
        Account account = accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(customer.getId(), "NGN")
                .flatMap(a -> accountRepository.findByIdWithLock(a.getId()))
                .orElseThrow(() -> new ResourceNotFoundException("Primary NGN account not found."));

        if (account.getStatus() != AccountStatus.ACTIVE) {
            throw new ValidationException("Account is not active for bill payments.");
        }
        cbnLimitPolicyService.validateOutflowAllowed(customer, account, amountMinor);
        if (account.getAvailableBalance() < amountMinor) {
            throw new InsufficientBalanceException("Insufficient available balance for bill payment.");
        }

        long availBefore = account.getAvailableBalance();
        account.setAvailableBalance(availBefore - amountMinor);
        accountRepository.save(account);

        String targetIdentifier = StringUtils.defaultIfBlank(request.getAccountNumber(), StringUtils.defaultString(request.getPhone(), "N/A"));
        String normalizedCat = request.getCategory().trim().toUpperCase();

        BankTransaction tx = bankTransactionRepository.save(BankTransaction.builder()
                .reference(reference)
                .idempotencyKey(idempotencyKey)
                .customer(customer)
                .account(account)
                .amount(amountMinor)
                .fee(0L)
                .currency(account.getCurrency())
                .type("DEBIT")
                .category("BILL_PAYMENT")
                .title(normalizedCat + " - " + request.getServiceCode().toUpperCase())
                .narration(StringUtils.defaultIfBlank(request.getPlanName(), normalizedCat + " purchase"))
                .status("PROCESSING")
                .recipientAccount(targetIdentifier)
                .recipientBankCode(request.getServiceCode())
                .build());

        ledgerEntryRepository.save(LedgerEntry.builder()
                .transaction(tx)
                .account(account)
                .entryType("DEBIT")
                .amount(amountMinor)
                .balanceBefore(availBefore)
                .balanceAfter(account.getAvailableBalance())
                .build());

        BillPayment bill = billPaymentRepository.save(BillPayment.builder()
                .transaction(tx)
                .customer(customer)
                .category(normalizedCat)
                .providerCode(request.getServiceCode().trim())
                .packagePlanId(request.getPlanId())
                .customerIdentifier(targetIdentifier)
                .amount(amountMinor)
                .status("PENDING")
                .build());

        if (isLocalSimulatedMode()) {
            String mockToken = "ELECTRICITY".equals(normalizedCat) ? "4829-1928-3847-1029-4812" : null;
            finalizeBillSuccess(account, tx, bill, reference, mockToken, customer);
            return buildPurchaseResponse(true, tx, reference, "Bill payment completed in local mock mode.", mockToken);
        }

        try {
            String path = purchasePathForCategory(normalizedCat);
            Map<String, Object> payload = buildPairgatePurchasePayload(normalizedCat, request, reference);
            JsonNode root = pairgatePost(path, payload);
            boolean ok = root.path("code").asInt(0) == 200
                    || "success".equalsIgnoreCase(root.path("status").asText(""));
            JsonNode data = root.has("data") && root.get("data").isObject() ? root.get("data") : root;

            if (!ok) {
                String failMsg = StringUtils.defaultIfBlank(firstText(root, "message"), "Bill provider declined purchase.");
                reverseBillDebit(account, tx, bill, amountMinor, failMsg);
                return buildPurchaseResponse(false, tx, reference, failMsg, null);
            }

            String extRef = StringUtils.defaultIfBlank(firstText(data, "reference", "reference_code"), reference);
            String token = firstText(data, "pin", "token");
            finalizeBillSuccess(account, tx, bill, extRef, token, customer);
            String okMsg = StringUtils.defaultIfBlank(firstText(root, "message"), "Transaction successful.");
            return buildPurchaseResponse(true, tx, extRef, okMsg, token);
        } catch (Exception ex) {
            reverseBillDebit(account, tx, bill, amountMinor, "Upstream VTU request failed");
            return buildPurchaseResponse(false, tx, reference, "Bill payment failed upstream. Funds remain intact.", null);
        }
    }

    private void finalizeBillSuccess(
            Account account, BankTransaction tx, BillPayment bill, String extRef, String token, Customer customer) {
        account.setLedgerBalance(Math.max(0L, account.getLedgerBalance() - tx.getAmount()));
        accountRepository.save(account);

        tx.setStatus("COMPLETED");
        bankTransactionRepository.save(tx);

        bill.setStatus("COMPLETED");
        bill.setExternalReference(extRef);
        bill.setToken(token);
        billPaymentRepository.save(bill);

        customerNotificationService.publish(customer.getIdentity(),
                "Bill Payment Successful",
                "Your " + bill.getCategory().toLowerCase() + " payment completed cleanly.",
                "transaction");
        auditService.record(customer.getIdentity().getId(), "BILL_PAYMENT_COMPLETED",
                "BILL_PAYMENT", tx.getReference(), bill.getCategory() + " / " + bill.getProviderCode());
    }

    private void reverseBillDebit(Account account, BankTransaction tx, BillPayment bill, long amountMinor, String reason) {
        long before = account.getAvailableBalance();
        account.setAvailableBalance(before + amountMinor);
        accountRepository.save(account);

        ledgerEntryRepository.save(LedgerEntry.builder()
                .transaction(tx)
                .account(account)
                .entryType("CREDIT")
                .amount(amountMinor)
                .balanceBefore(before)
                .balanceAfter(account.getAvailableBalance())
                .build());

        tx.setStatus("FAILED");
        tx.setFailureReason(StringUtils.left(reason, 500));
        bankTransactionRepository.save(tx);

        bill.setStatus("FAILED");
        billPaymentRepository.save(bill);
    }

    private Map<String, Object> buildPurchaseResponse(
            boolean success, BankTransaction tx, String ref, String message, String token) {
        Map<String, Object> res = new LinkedHashMap<>();
        res.put("success", success);
        res.put("transactionId", String.valueOf(tx.getId()));
        res.put("reference", ref);
        res.put("message", message);
        if (token != null) {
            res.put("token", token);
        }
        return res;
    }

    private String purchasePathForCategory(String category) {
        return switch (category) {
            case "AIRTIME" -> "/airtime/purchase";
            case "DATA" -> "/data/purchase";
            case "ELECTRICITY" -> "/electricity/purchase";
            default -> "/cable/purchase";
        };
    }

    private Map<String, Object> buildPairgatePurchasePayload(String category, VtuPurchaseRequest req, String ref) {
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("provider_id", req.getServiceCode().trim());
        payload.put("reference", ref);
        switch (category) {
            case "AIRTIME" -> {
                payload.put("amount", req.getAmount());
                payload.put("recipient", StringUtils.defaultString(req.getPhone()));
            }
            case "DATA" -> {
                payload.put("plan_id", StringUtils.defaultString(req.getPlanId()));
                payload.put("recipient", StringUtils.defaultString(req.getPhone()));
            }
            case "ELECTRICITY" -> {
                payload.put("meter_number", StringUtils.defaultString(req.getAccountNumber()));
                payload.put("meter_type", "postpaid".equalsIgnoreCase(req.getMeterType()) ? 2 : 1);
                payload.put("amount", req.getAmount());
                payload.put("phone", StringUtils.defaultString(req.getPhone()));
            }
            default -> {
                payload.put("plan_id", StringUtils.defaultString(req.getPlanId()));
                payload.put("smartcard", StringUtils.defaultString(req.getAccountNumber()));
                payload.put("phone", StringUtils.defaultString(req.getPhone()));
            }
        }
        return payload;
    }

    private String toPairgateSegment(String category) {
        String c = StringUtils.defaultString(category).trim().toLowerCase();
        return switch (c) {
            case "airtime" -> "airtime";
            case "data" -> "data";
            case "electricity" -> "electricity";
            default -> "tv";
        };
    }

    private JsonNode pairgateGet(String path) {
        ensurePairgateConfigured();
        String uri = (pairgateProperties.testMode() ? "/test" : "") + path;
        String raw = pairgateRestClient.get()
                .uri(uri)
                .header("Authorization", "Bearer " + pairgateProperties.apiKey().trim())
                .retrieve()
                .body(String.class);
        try {
            return objectMapper.readTree(raw);
        } catch (Exception ex) {
            throw new IllegalStateException("Failed to parse Pairgate catalog response.", ex);
        }
    }

    private JsonNode pairgatePost(String path, Map<String, Object> body) {
        ensurePairgateConfigured();
        String uri = (pairgateProperties.testMode() ? "/test" : "") + path;
        String raw = pairgateRestClient.post()
                .uri(uri)
                .contentType(MediaType.APPLICATION_JSON)
                .header("Authorization", "Bearer " + pairgateProperties.apiKey().trim())
                .body(body)
                .retrieve()
                .body(String.class);
        try {
            return objectMapper.readTree(raw);
        } catch (Exception ex) {
            throw new IllegalStateException("Failed to parse Pairgate transaction response.", ex);
        }
    }

    private void ensurePairgateConfigured() {
        if (StringUtils.isBlank(pairgateProperties.apiKey())) {
            throw new IllegalStateException("PAIRGATE_API_KEY is not configured on the backend.");
        }
    }

    private boolean isLocalSimulatedMode() {
        return environment.acceptsProfiles(Profiles.of("local")) && StringUtils.isBlank(pairgateProperties.apiKey());
    }

    private List<Map<String, Object>> defaultLocalProviders(String category) {
        if ("airtime".equalsIgnoreCase(category) || "data".equalsIgnoreCase(category)) {
            return List.of(
                    Map.of("id", "mtn", "name", "MTN Nigeria", "code", "mtn", "category", category),
                    Map.of("id", "airtel", "name", "Airtel Nigeria", "code", "airtel", "category", category),
                    Map.of("id", "glo", "name", "Globacom", "code", "glo", "category", category),
                    Map.of("id", "9mobile", "name", "9mobile", "code", "9mobile", "category", category)
            );
        }
        if ("electricity".equalsIgnoreCase(category)) {
            return List.of(
                    Map.of("id", "ikeja-electric", "name", "Ikeja Electric (IKEDC)", "code", "ikeja-electric", "category", category),
                    Map.of("id", "eko-electric", "name", "Eko Electric (EKEDC)", "code", "eko-electric", "category", category)
            );
        }
        return List.of(
                Map.of("id", "dstv", "name", "DStv", "code", "dstv", "category", category),
                Map.of("id", "gotv", "name", "GOtv", "code", "gotv", "category", category)
        );
    }

    private JsonNode extractListNode(JsonNode root, String... keys) {
        if (root == null) return null;
        if (root.isArray()) return root;
        for (String key : keys) {
            if (root.has(key) && root.get(key).isArray()) {
                return root.get(key);
            }
        }
        if (root.has("data") && root.get("data").isObject()) {
            return extractListNode(root.get("data"), keys);
        }
        return null;
    }

    private String firstText(JsonNode node, String... keys) {
        if (node == null) return null;
        for (String k : keys) {
            if (node.has(k) && !node.get(k).isNull()) {
                String v = node.get(k).asText();
                if (StringUtils.isNotBlank(v)) return v.trim();
            }
        }
        return null;
    }
}
