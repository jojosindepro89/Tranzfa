package io.tranzfa.core.vtu.service;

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
import lombok.extern.slf4j.Slf4j;
import org.apache.commons.lang3.StringUtils;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.core.env.Environment;
import org.springframework.core.env.Profiles;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientResponseException;

import java.math.BigDecimal;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicLong;
import java.util.regex.Pattern;

@Slf4j
@Service
public class VtuProxyService {

    private static final long CATALOG_CACHE_TTL_MS = 5 * 60 * 1000L;
    private static final long SCOPE_COOLDOWN_MS = 30 * 1000L;
    private static final Pattern UUID_PATTERN = Pattern.compile(
            "^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$");

    private static final Set<String> MTN_PREFIXES_5 = Set.of("07025", "07026");
    private static final Set<String> SMILE_PREFIXES_5 = Set.of("07020");
    private static final Set<String> MTN_PREFIXES_4 = Set.of(
            "0703", "0704", "0706", "0707", "0803", "0806", "0810",
            "0813", "0814", "0816", "0903", "0906", "0913", "0916");
    private static final Set<String> AIRTEL_PREFIXES_4 = Set.of(
            "0701", "0708", "0802", "0808", "0812", "0901", "0902",
            "0904", "0907", "0911", "0912");
    private static final Set<String> GLO_PREFIXES_4 = Set.of(
            "0705", "0805", "0807", "0811", "0815", "0905", "0915");
    private static final Set<String> T2MOBILE_PREFIXES_4 = Set.of(
            "0809", "0817", "0818", "0908", "0909");

    private static final Map<String, String> DISCO_ALIASES = Map.ofEntries(
            Map.entry("ikeja-electric", "ikedc"),
            Map.entry("ikeja", "ikedc"),
            Map.entry("eko-electric", "ekedc"),
            Map.entry("eko", "ekedc"),
            Map.entry("ekedp", "ekedc"),
            Map.entry("abuja-electric", "aedc"),
            Map.entry("abuja", "aedc"),
            Map.entry("ibadan-electric", "ibedc"),
            Map.entry("ibadan", "ibedc"),
            Map.entry("benin-electric", "bedc"),
            Map.entry("benin", "bedc"),
            Map.entry("enugu-electric", "eedc"),
            Map.entry("enugu", "eedc"),
            Map.entry("jos-electric", "jed"),
            Map.entry("jos", "jed"),
            Map.entry("jedc", "jed"),
            Map.entry("kaduna-electric", "kaedco"),
            Map.entry("kaduna", "kaedco"),
            Map.entry("kano-electric", "kedco"),
            Map.entry("kano", "kedco"),
            Map.entry("portharcourt-electric", "phed"),
            Map.entry("port-harcourt-electric", "phed"),
            Map.entry("phedc", "phed"),
            Map.entry("yola-electric", "yedc"),
            Map.entry("yola", "yedc"),
            Map.entry("aba-electric", "abedc"),
            Map.entry("aba", "abedc")
    );

    private record CachedList(long expiresAtMs, List<Map<String, Object>> items) {}

    private final VtuProperties vtuProperties;
    private final RestClient vtuRestClient;
    private final ObjectMapper objectMapper;
    private final AccountRepository accountRepository;
    private final BankTransactionRepository bankTransactionRepository;
    private final LedgerEntryRepository ledgerEntryRepository;
    private final BillPaymentRepository billPaymentRepository;
    private final CbnLimitPolicyService cbnLimitPolicyService;
    private final CustomerNotificationService customerNotificationService;
    private final AuditService auditService;
    private final Environment environment;

    private final ConcurrentHashMap<String, CachedList> providerCache = new ConcurrentHashMap<>();
    private final ConcurrentHashMap<String, CachedList> packageCache = new ConcurrentHashMap<>();
    private final AtomicLong billsReadScopeMissingUntilMs = new AtomicLong(0L);

    public VtuProxyService(
            VtuProperties vtuProperties,
            @Qualifier("vtuRestClient") RestClient vtuRestClient,
            ObjectMapper objectMapper,
            AccountRepository accountRepository,
            BankTransactionRepository bankTransactionRepository,
            LedgerEntryRepository ledgerEntryRepository,
            BillPaymentRepository billPaymentRepository,
            CbnLimitPolicyService cbnLimitPolicyService,
            CustomerNotificationService customerNotificationService,
            AuditService auditService,
            Environment environment) {
        this.vtuProperties = vtuProperties;
        this.vtuRestClient = vtuRestClient;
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
        String catalogType = toVtuCatalogType(category);
        if (isLocalSimulatedMode()) {
            return Map.of("providers", defaultVtuCatalogProviders(category));
        }

        long now = System.currentTimeMillis();
        CachedList cached = providerCache.get(catalogType);
        if (cached != null && cached.expiresAtMs() > now) {
            return Map.of("providers", cached.items());
        }

        if (billsReadScopeMissingUntilMs.get() > now) {
            return Map.of(
                    "providers", defaultVtuCatalogProviders(category),
                    "catalogSource", "static_fallback",
                    "warning", "VTU.ng key lacks the bills:read scope. Using standard VTU.ng provider slugs.");
        }

        try {
            JsonNode root = vtuGet("/bills/catalog?type=" + URLEncoder.encode(catalogType, StandardCharsets.UTF_8));
            List<Map<String, Object>> providers = parseCatalogProviders(root, catalogType, category);
            if (!providers.isEmpty()) {
                providerCache.put(catalogType, new CachedList(now + CATALOG_CACHE_TTL_MS, providers));
                return Map.of("providers", providers);
            }
            return Map.of("providers", defaultVtuCatalogProviders(category));
        } catch (VtuApiException ex) {
            if ("invalid_scope".equalsIgnoreCase(ex.errorCode) || ex.statusCode == 403) {
                billsReadScopeMissingUntilMs.set(now + SCOPE_COOLDOWN_MS);
                log.warn("VTU.ng /bills/catalog denied (code={}, status={}): {}. Serving standard VTU.ng providers.",
                        ex.errorCode, ex.statusCode, ex.getMessage());
                return Map.of(
                        "providers", defaultVtuCatalogProviders(category),
                        "catalogSource", "static_fallback",
                        "warning", ex.getMessage());
            }
            throw ex;
        }
    }

    public Map<String, Object> fetchPackages(String category, String providerCode) {
        if (isLocalSimulatedMode()) {
            return Map.of("packages", List.of());
        }
        String normalizedSlug = normalizeSlugForCategory(category, providerCode);
        String cacheKey = toVtuCatalogType(category) + ":" + normalizedSlug;
        long now = System.currentTimeMillis();
        CachedList cached = packageCache.get(cacheKey);
        if (cached != null && cached.expiresAtMs() > now) {
            return Map.of("packages", cached.items());
        }

        String encodedSlug = URLEncoder.encode(normalizedSlug, StandardCharsets.UTF_8);
        String path = isCableCategory(category)
                ? "/bills/cable-packages?provider=" + encodedSlug
                : "/bills/data-plans?network=" + encodedSlug;

        try {
            JsonNode root = vtuGet(path);
            JsonNode dataNode = extractListNode(root, "data", "packages", "plans", "items");
            List<Map<String, Object>> packages = new ArrayList<>();
            if (dataNode != null && dataNode.isArray()) {
                for (JsonNode item : dataNode) {
                    packages.add(normalizePackageItem(item));
                }
            }
            if (!packages.isEmpty()) {
                packageCache.put(cacheKey, new CachedList(now + CATALOG_CACHE_TTL_MS, packages));
            }
            return Map.of("packages", packages);
        } catch (VtuApiException ex) {
            Map<String, Object> err = new LinkedHashMap<>();
            err.put("packages", List.of());
            err.put("errorCode", ex.errorCode);
            err.put("errorMessage", ex.getMessage());
            return err;
        }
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

        String normalizedSlug = isElectricity
                ? normalizeElectricitySlug(request.getServiceCode())
                : normalizeCableSlug(request.getServiceCode());

        Map<String, Object> payload = new LinkedHashMap<>();
        String path;
        if (isElectricity) {
            path = "/bills/electricity/verify-meter";
            payload.put("disco_slug", normalizedSlug);
            payload.put("meter_number", request.getAccountNumber().trim());
            payload.put("meter_type", "postpaid".equals(normalizedType) ? "postpaid" : "prepaid");
        } else {
            path = "/bills/cable-tv/verify-smartcard";
            payload.put("provider", normalizedSlug);
            payload.put("smartcard_number", request.getAccountNumber().trim());
        }

        try {
            JsonNode root = vtuPost(path, payload, null);
            JsonNode verification = root.has("verification") && root.get("verification").isObject()
                    ? root.get("verification")
                    : (root.has("data") && root.get("data").isObject() ? root.get("data") : root);
            String customerName = firstText(verification, "customer_name", "customerName", "name");

            Map<String, Object> res = new LinkedHashMap<>();
            boolean valid = StringUtils.isNotBlank(customerName);
            res.put("isValid", valid);
            res.put("customerName", StringUtils.defaultString(customerName));
            res.put("meterType", firstText(verification, "meter_type") != null
                    ? firstText(verification, "meter_type")
                    : request.getType());
            if (!valid) {
                res.put("errorMessage", StringUtils.defaultIfBlank(
                        firstText(root, "message"), "Customer verification failed."));
            }
            return res;
        } catch (VtuApiException ex) {
            Map<String, Object> res = new LinkedHashMap<>();
            res.put("isValid", false);
            res.put("customerName", "");
            res.put("meterType", request.getType());
            res.put("errorCode", ex.errorCode);
            res.put("errorMessage", ex.getMessage());
            return res;
        }
    }

    @Transactional
    public Map<String, Object> purchase(Customer customer, VtuPurchaseRequest request) {
        String reference = "VTU-" + CodeGenerationUtil.generateNumericString(12);
        String rawIdemKey = StringUtils.defaultIfBlank(request.getIdempotencyKey(), reference);

        var existingTx = bankTransactionRepository.findByIdempotencyKey(rawIdemKey);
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

        String targetIdentifier = StringUtils.defaultIfBlank(
                request.getAccountNumber(), StringUtils.defaultString(request.getPhone(), "N/A"));
        String normalizedCat = request.getCategory().trim().toUpperCase();

        BankTransaction tx = bankTransactionRepository.save(BankTransaction.builder()
                .reference(reference)
                .idempotencyKey(rawIdemKey)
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
            finalizeBillSuccess(account, tx, bill, reference, mockToken, null, customer);
            return buildPurchaseResponse(true, tx, reference, "Bill payment completed in local mock mode.", mockToken);
        }

        try {
            String path = purchasePathForCategory(normalizedCat);
            Map<String, Object> payload = buildVtuPurchasePayload(normalizedCat, request);
            String vtuIdempotencyUuid = toVtuUuidIdempotencyKey(rawIdemKey);
            JsonNode root = vtuPost(path, payload, vtuIdempotencyUuid);

            JsonNode txNode = root.has("transaction") && root.get("transaction").isObject()
                    ? root.get("transaction")
                    : (root.has("data") && root.get("data").isObject() ? root.get("data") : root);

            String extRef = StringUtils.defaultIfBlank(
                    firstText(txNode, "reference", "id", "reference_code"), reference);
            String statusValue = extractStatusValue(txNode, root);

            if (!isSandboxEnvironment()
                    && "processing".equalsIgnoreCase(statusValue)
                    && StringUtils.isNotBlank(extRef)) {
                JsonNode refreshed = pollLiveTransactionBriefly(extRef);
                if (refreshed != null) {
                    txNode = refreshed;
                    statusValue = extractStatusValue(txNode, root);
                }
            }

            if (isFailureStatus(statusValue)) {
                String failMsg = StringUtils.defaultIfBlank(
                        firstText(txNode, "failure_reason", "cancellation_reason"),
                        StringUtils.defaultIfBlank(firstText(root, "message"), "Bill provider declined purchase."));
                reverseBillDebit(account, tx, bill, amountMinor, failMsg);
                return buildPurchaseResponse(false, tx, extRef, failMsg, null);
            }

            JsonNode metadata = txNode.has("metadata") && txNode.get("metadata").isObject()
                    ? txNode.get("metadata")
                    : txNode;
            String token = firstText(metadata, "electricity_token", "token", "pin");
            String units = firstText(metadata, "electricity_units", "units");

            finalizeBillSuccess(account, tx, bill, extRef, token, units, customer);
            String okMsg = StringUtils.defaultIfBlank(firstText(root, "message"), "Transaction successful.");
            return buildPurchaseResponse(true, tx, extRef, okMsg, token);
        } catch (VtuApiException ex) {
            reverseBillDebit(account, tx, bill, amountMinor, ex.getMessage());
            return buildPurchaseResponse(false, tx, reference, ex.getMessage(), null);
        } catch (Exception ex) {
            log.warn("VTU.ng upstream purchase failed ref={}", reference, ex);
            reverseBillDebit(account, tx, bill, amountMinor, "Upstream VTU request failed");
            return buildPurchaseResponse(false, tx, reference,
                    "Bill payment failed upstream. Funds remain intact.", null);
        }
    }

    private JsonNode pollLiveTransactionBriefly(String extRef) {
        String encodedRef = URLEncoder.encode(extRef, StandardCharsets.UTF_8);
        for (int attempt = 0; attempt < 2; attempt++) {
            try {
                Thread.sleep(1500L);
                JsonNode polled = vtuGet("/transactions/" + encodedRef + "?type=bill_payment");
                JsonNode data = polled.has("data") && polled.get("data").isObject()
                        ? polled.get("data")
                        : (polled.has("transaction") && polled.get("transaction").isObject()
                                ? polled.get("transaction")
                                : polled);
                String status = extractStatusValue(data, polled);
                if (!"processing".equalsIgnoreCase(status) && !"pending".equalsIgnoreCase(status)) {
                    return data;
                }
            } catch (InterruptedException ie) {
                Thread.currentThread().interrupt();
                return null;
            } catch (VtuApiException apiEx) {
                // Stop immediately on 403/404 to protect key reputation.
                return null;
            } catch (Exception ignored) {
                return null;
            }
        }
        return null;
    }

    private void finalizeBillSuccess(
            Account account,
            BankTransaction tx,
            BillPayment bill,
            String extRef,
            String token,
            String units,
            Customer customer) {
        account.setLedgerBalance(Math.max(0L, account.getLedgerBalance() - tx.getAmount()));
        accountRepository.save(account);

        tx.setStatus("COMPLETED");
        bankTransactionRepository.save(tx);

        bill.setStatus("COMPLETED");
        bill.setExternalReference(extRef);
        bill.setToken(token);
        bill.setUnits(units);
        billPaymentRepository.save(bill);

        customerNotificationService.publish(customer.getIdentity(),
                "Bill Payment Successful",
                "Your " + bill.getCategory().toLowerCase() + " payment completed cleanly.",
                "transaction");
        auditService.record(customer.getIdentity().getId(), "BILL_PAYMENT_COMPLETED",
                "BILL_PAYMENT", tx.getReference(), bill.getCategory() + " / " + bill.getProviderCode());
    }

    private void reverseBillDebit(
            Account account, BankTransaction tx, BillPayment bill, long amountMinor, String reason) {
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
            case "AIRTIME" -> "/bills/airtime";
            case "DATA" -> "/bills/data";
            case "ELECTRICITY" -> "/bills/electricity";
            default -> "/bills/cable-tv";
        };
    }

    private Map<String, Object> buildVtuPurchasePayload(String category, VtuPurchaseRequest req) {
        Map<String, Object> payload = new LinkedHashMap<>();
        switch (category) {
            case "AIRTIME" -> {
                String network = normalizeNetworkSlug(req.getServiceCode());
                String phone = StringUtils.defaultString(req.getPhone()).trim();
                payload.put("phone", phone);
                payload.put("network", network);
                payload.put("amount", req.getAmount());
                payload.put("ported", resolvePortedFlag(req.getPorted(), phone, network));
            }
            case "DATA" -> {
                String network = normalizeNetworkSlug(req.getServiceCode());
                String phone = StringUtils.defaultString(req.getPhone()).trim();
                payload.put("phone", phone);
                payload.put("network", network);
                payload.put("variation_code", StringUtils.defaultString(req.getPlanId()).trim());
                payload.put("ported", resolvePortedFlag(req.getPorted(), phone, network));
            }
            case "ELECTRICITY" -> {
                payload.put("disco_slug", normalizeElectricitySlug(req.getServiceCode()));
                payload.put("meter_number", StringUtils.defaultString(req.getAccountNumber()).trim());
                payload.put("meter_type", "postpaid".equalsIgnoreCase(req.getMeterType()) ? "postpaid" : "prepaid");
                payload.put("amount", req.getAmount());
            }
            default -> {
                String planId = StringUtils.defaultString(req.getPlanId()).trim();
                payload.put("provider", normalizeCableSlug(req.getServiceCode()));
                payload.put("smartcard_number", StringUtils.defaultString(req.getAccountNumber()).trim());
                if (StringUtils.isNotBlank(planId)) {
                    payload.put("subscription_type", "change");
                    payload.put("variation_code", planId);
                    payload.put("amount", req.getAmount());
                    payload.put("quantity", 1);
                } else {
                    payload.put("subscription_type", "renew");
                    payload.put("quantity", 1);
                }
            }
        }
        return payload;
    }

    private boolean resolvePortedFlag(Boolean explicitPorted, String phone, String targetNetworkSlug) {
        if (explicitPorted != null) {
            return explicitPorted;
        }
        String detected = detectNigerianNetworkSlug(phone);
        return detected != null && !detected.equalsIgnoreCase(targetNetworkSlug);
    }

    private String detectNigerianNetworkSlug(String rawPhone) {
        String digits = StringUtils.defaultString(rawPhone).replaceAll("[^0-9]", "");
        if (digits.startsWith("00234") && digits.length() >= 8) {
            digits = "0" + digits.substring(5);
        } else if (digits.startsWith("234") && digits.length() >= 6) {
            digits = "0" + digits.substring(3);
        } else if (digits.length() >= 3 && !digits.startsWith("0")
                && (digits.startsWith("7") || digits.startsWith("8") || digits.startsWith("9"))) {
            digits = "0" + digits;
        }
        if (digits.length() >= 5) {
            String p5 = digits.substring(0, 5);
            if (MTN_PREFIXES_5.contains(p5)) return "mtn";
            if (SMILE_PREFIXES_5.contains(p5)) return "smile";
        }
        if (digits.length() >= 4) {
            String p4 = digits.substring(0, 4);
            if (MTN_PREFIXES_4.contains(p4)) return "mtn";
            if (AIRTEL_PREFIXES_4.contains(p4)) return "airtel";
            if (GLO_PREFIXES_4.contains(p4)) return "glo";
            if (T2MOBILE_PREFIXES_4.contains(p4)) return "t2mobile";
        }
        return null;
    }

    private String toVtuCatalogType(String category) {
        String c = StringUtils.defaultString(category).trim().toLowerCase();
        return switch (c) {
            case "airtime" -> "airtime";
            case "data" -> "data";
            case "electricity" -> "electricity";
            default -> "cable_tv";
        };
    }

    private boolean isCableCategory(String category) {
        String c = StringUtils.defaultString(category).trim().toLowerCase();
        return "cabletv".equals(c) || "cable_tv".equals(c) || "cable".equals(c);
    }

    private String normalizeSlugForCategory(String category, String raw) {
        String c = StringUtils.defaultString(category).trim().toLowerCase();
        if ("electricity".equals(c)) {
            return normalizeElectricitySlug(raw);
        }
        if (isCableCategory(c)) {
            return normalizeCableSlug(raw);
        }
        return normalizeNetworkSlug(raw);
    }

    private String normalizeNetworkSlug(String raw) {
        String slug = StringUtils.defaultString(raw).trim().toLowerCase();
        if ("9mobile".equals(slug) || "etisalat".equals(slug) || "9mobile-ng".equals(slug)) {
            return "t2mobile";
        }
        return slug;
    }

    private String normalizeElectricitySlug(String raw) {
        String slug = StringUtils.defaultString(raw).trim().toLowerCase();
        return DISCO_ALIASES.getOrDefault(slug, slug);
    }

    private String normalizeCableSlug(String raw) {
        return StringUtils.defaultString(raw).trim().toLowerCase();
    }

    private List<Map<String, Object>> parseCatalogProviders(JsonNode root, String catalogType, String originalCategory) {
        List<Map<String, Object>> result = new ArrayList<>();
        JsonNode dataNode = extractListNode(root, "data", "providers", "items");
        if (dataNode == null || !dataNode.isArray()) {
            return result;
        }
        for (JsonNode entry : dataNode) {
            if (entry.has("providers") && entry.get("providers").isArray()) {
                String type = entry.path("type").asText("");
                if (StringUtils.isBlank(type) || type.equalsIgnoreCase(catalogType)) {
                    for (JsonNode p : entry.get("providers")) {
                        addNormalizedProvider(result, p, originalCategory);
                    }
                }
            } else if (entry.has("slug") || entry.has("code") || entry.has("name")) {
                addNormalizedProvider(result, entry, originalCategory);
            }
        }
        return result;
    }

    private void addNormalizedProvider(List<Map<String, Object>> out, JsonNode item, String category) {
        String slug = firstText(item, "slug", "code", "id");
        String fullName = firstText(item, "name", "label");
        String label = firstText(item, "label", "name");
        if (StringUtils.isBlank(slug) || StringUtils.isBlank(fullName)) {
            return;
        }
        Map<String, Object> map = new LinkedHashMap<>();
        map.put("id", slug);
        map.put("slug", slug);
        map.put("code", slug);
        map.put("name", StringUtils.defaultIfBlank(label, fullName));
        map.put("fullName", fullName);
        map.put("category", category);
        out.add(map);
    }

    private Map<String, Object> normalizePackageItem(JsonNode item) {
        Map<String, Object> pkg = new LinkedHashMap<>();
        String code = StringUtils.defaultString(firstText(item, "variation_code", "plan_id", "planId", "code", "id"));
        String name = StringUtils.defaultString(firstText(item, "name", "plan_name", "title"));
        JsonNode amountNode = item.has("amount") ? item.get("amount") : item.get("price");
        double amount = amountNode != null && !amountNode.isNull() ? amountNode.asDouble(0.0) : 0.0;
        pkg.put("planId", code);
        pkg.put("variation_code", code);
        pkg.put("name", name);
        pkg.put("price", amount);
        pkg.put("amount", amount);
        if (item.has("fixed_price")) {
            pkg.put("fixedPrice", item.get("fixed_price").asBoolean(true));
        }
        return pkg;
    }

    private JsonNode vtuGet(String path) {
        ensureVtuConfigured();
        try {
            String raw = vtuRestClient.get()
                    .uri(path)
                    .header("Authorization", "Bearer " + vtuProperties.secretKey().trim())
                    .retrieve()
                    .body(String.class);
            return objectMapper.readTree(raw);
        } catch (RestClientResponseException ex) {
            throw toVtuApiException(ex);
        } catch (VtuApiException ex) {
            throw ex;
        } catch (Exception ex) {
            throw new IllegalStateException("Failed to fetch VTU.ng catalog response.", ex);
        }
    }

    private JsonNode vtuPost(String path, Map<String, Object> body, String idempotencyUuid) {
        ensureVtuConfigured();
        try {
            RestClient.RequestBodySpec spec = vtuRestClient.post()
                    .uri(path)
                    .contentType(MediaType.APPLICATION_JSON)
                    .header("Authorization", "Bearer " + vtuProperties.secretKey().trim());
            if (StringUtils.isNotBlank(idempotencyUuid)) {
                spec = spec.header("Idempotency-Key", idempotencyUuid);
            }
            String raw = spec.body(body)
                    .retrieve()
                    .body(String.class);
            return objectMapper.readTree(raw);
        } catch (RestClientResponseException ex) {
            throw toVtuApiException(ex);
        } catch (VtuApiException ex) {
            throw ex;
        } catch (Exception ex) {
            throw new IllegalStateException("Failed to process VTU.ng request.", ex);
        }
    }

    private VtuApiException toVtuApiException(RestClientResponseException ex) {
        int status = ex.getStatusCode().value();
        String rawBody = ex.getResponseBodyAsString();
        String code = "vtu_http_" + status;
        String msg = "Bill payment provider returned HTTP " + status + ".";
        if (StringUtils.isNotBlank(rawBody)) {
            try {
                JsonNode root = objectMapper.readTree(rawBody);
                JsonNode errNode = root.has("error") && root.get("error").isObject() ? root.get("error") : root;
                code = StringUtils.defaultIfBlank(firstText(errNode, "code"), code);
                msg = StringUtils.defaultIfBlank(
                        firstText(errNode, "message"),
                        StringUtils.defaultIfBlank(firstText(root, "message"), msg));
            } catch (Exception ignored) {
                // Keep default HTTP status message if response is non-JSON.
            }
        }
        return new VtuApiException(status, code, msg, ex);
    }

    private String toVtuUuidIdempotencyKey(String key) {
        if (UUID_PATTERN.matcher(key).matches()) {
            return key;
        }
        return UUID.nameUUIDFromBytes(("tranzfa-vtu:" + key).getBytes(StandardCharsets.UTF_8)).toString();
    }

    private String extractStatusValue(JsonNode txNode, JsonNode root) {
        if (txNode != null) {
            JsonNode statusNode = txNode.get("status");
            if (statusNode != null) {
                if (statusNode.isObject()) {
                    String val = firstText(statusNode, "value");
                    if (StringUtils.isNotBlank(val)) return val;
                } else if (statusNode.isTextual()) {
                    return statusNode.asText().trim();
                }
            }
        }
        return StringUtils.defaultString(firstText(root, "status"));
    }

    private boolean isFailureStatus(String statusValue) {
        String s = StringUtils.defaultString(statusValue).trim().toLowerCase();
        return "failed".equals(s) || "refunded".equals(s) || "cancelled".equals(s) || "error".equals(s);
    }

    private void ensureVtuConfigured() {
        if (StringUtils.isBlank(vtuProperties.secretKey())) {
            throw new IllegalStateException("VTU_SECRET_KEY is not configured on the backend.");
        }
    }

    private boolean isSandboxEnvironment() {
        return vtuProperties.secretKey().trim().startsWith("vtu_sk_test_")
                || StringUtils.defaultString(vtuProperties.baseUrl()).contains("sandbox.vtu.ng");
    }

    private boolean isLocalSimulatedMode() {
        return environment.acceptsProfiles(Profiles.of("local")) && StringUtils.isBlank(vtuProperties.secretKey());
    }

    private List<Map<String, Object>> defaultVtuCatalogProviders(String category) {
        String c = StringUtils.defaultString(category).trim().toLowerCase();
        if ("airtime".equals(c)) {
            return List.of(
                    providerMap("mtn", "MTN", "MTN Nigeria", category),
                    providerMap("glo", "Glo", "Globacom", category),
                    providerMap("airtel", "Airtel", "Airtel Nigeria", category),
                    providerMap("t2mobile", "T2mobile", "T2mobile Nigeria", category)
            );
        }
        if ("data".equals(c)) {
            return List.of(
                    providerMap("mtn", "MTN", "MTN Nigeria", category),
                    providerMap("glo", "Glo", "Globacom", category),
                    providerMap("airtel", "Airtel", "Airtel Nigeria", category),
                    providerMap("t2mobile", "T2mobile", "T2mobile Nigeria", category),
                    providerMap("smile", "Smile", "Smile Communications", category)
            );
        }
        if ("electricity".equals(c)) {
            return List.of(
                    providerMap("ikedc", "IKEDC", "Ikeja Electricity Distribution Company", category),
                    providerMap("ekedc", "EKEDC", "Eko Electricity Distribution Company", category),
                    providerMap("aedc", "AEDC", "Abuja Electricity Distribution Company", category),
                    providerMap("ibedc", "IBEDC", "Ibadan Electricity Distribution Company", category),
                    providerMap("bedc", "BEDC", "Benin Electricity Distribution Company", category),
                    providerMap("eedc", "EEDC", "Enugu Electricity Distribution Company", category),
                    providerMap("phed", "PHED", "Port Harcourt Electricity Distribution Company", category),
                    providerMap("kedco", "KEDCO", "Kano Electricity Distribution Company", category),
                    providerMap("kaedco", "KAEDCO", "Kaduna Electricity Distribution Company", category),
                    providerMap("jed", "JED", "Jos Electricity Distribution", category),
                    providerMap("abedc", "ABEDC", "Aba Electricity Distribution Company", category),
                    providerMap("yedc", "YEDC", "Yola Electricity Distribution Company", category)
            );
        }
        return List.of(
                providerMap("dstv", "DStv", "DStv", category),
                providerMap("gotv", "GOtv", "GOtv", category),
                providerMap("startimes", "StarTimes", "StarTimes", category)
        );
    }

    private Map<String, Object> providerMap(String slug, String name, String fullName, String category) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", slug);
        m.put("slug", slug);
        m.put("code", slug);
        m.put("name", name);
        m.put("fullName", fullName);
        m.put("category", category);
        return m;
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

    private static final class VtuApiException extends RuntimeException {
        private final int statusCode;
        private final String errorCode;

        VtuApiException(int statusCode, String errorCode, String message, Throwable cause) {
            super(message, cause);
            this.statusCode = statusCode;
            this.errorCode = errorCode;
        }
    }
}
