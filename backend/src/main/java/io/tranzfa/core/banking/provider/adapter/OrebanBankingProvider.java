package io.tranzfa.core.banking.provider.adapter;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import io.tranzfa.core.banking.provider.CoreBankingProvider;
import io.tranzfa.core.banking.provider.CreateAccountRequest;
import io.tranzfa.core.banking.provider.CreateAccountResponse;
import io.tranzfa.core.banking.provider.KycOnboardingSyncRequest;
import io.tranzfa.core.banking.provider.KycOnboardingSyncResponse;
import io.tranzfa.core.banking.provider.NameEnquiryRequest;
import io.tranzfa.core.banking.provider.NameEnquiryResponse;
import io.tranzfa.core.banking.provider.ProviderCardIssueRequest;
import io.tranzfa.core.banking.provider.ProviderCardIssueResponse;
import io.tranzfa.core.banking.provider.ProviderTransferRequest;
import io.tranzfa.core.banking.provider.ProviderTransferResponse;
import io.tranzfa.core.banking.provider.exception.BankingProviderException;
import io.tranzfa.core.banking.provider.exception.IdentityVerificationFailedException;
import io.tranzfa.core.config.OrebanProperties;
import lombok.extern.slf4j.Slf4j;
import org.apache.commons.lang3.StringUtils;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatusCode;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

import java.math.BigDecimal;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.function.Consumer;

/**
 * Adapter integrating Oreban Core Banking System (CBS) for customer onboarding,
 * KYC verification synchronization, NUBAN allocation, NIBSS transfers, and card issuing.
 */
@Slf4j
@Component("orebanBankingProvider")
public class OrebanBankingProvider implements CoreBankingProvider {

    public static final String PROVIDER_NAME = "OREBAN";

    private final OrebanProperties properties;
    private final RestClient orebanRestClient;
    private final ObjectMapper objectMapper;

    public OrebanBankingProvider(
            OrebanProperties properties,
            @Qualifier("orebanRestClient") RestClient orebanRestClient,
            ObjectMapper objectMapper) {
        this.properties = properties;
        this.orebanRestClient = orebanRestClient;
        this.objectMapper = objectMapper;
    }

    @Override
    public String getProviderName() {
        return PROVIDER_NAME;
    }

    @Override
    public CreateAccountResponse createAccount(CreateAccountRequest request) {
        log.info("[OREBAN-CBS] Requesting customer onboarding and NUBAN allocation.");

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("firstName", request.firstName());
        if (StringUtils.isNotBlank(request.middleName())) {
            payload.put("middleName", request.middleName().trim());
        }
        payload.put("lastName", request.lastName());
        if (StringUtils.isNotBlank(request.dateOfBirth())) {
            payload.put("dateOfBirth", request.dateOfBirth().trim());
        }
        payload.put("phone", request.phone());
        payload.put("email", request.email());
        if (StringUtils.isNotBlank(request.bvnOrNin())) {
            String idNum = request.bvnOrNin().trim();
            payload.put("identityNumber", idNum);
            payload.put("bvn", idNum);
        }
        payload.put("currency", StringUtils.defaultIfBlank(request.currency(), "NGN"));

        JsonNode data = unwrapData(postJson(properties.createAccountPath(), payload, true));
        String accountNumber = firstText(data, "accountNumber", "account_number", "nuban");
        if (StringUtils.isBlank(accountNumber)) {
            throw new BankingProviderException("Oreban CBS returned an empty NUBAN account number.");
        }

        int fallbackTier = StringUtils.isNotBlank(request.bvnOrNin()) ? 2 : 1;
        int tierLevel = data.has("tierLevel") ? data.path("tierLevel").asInt(fallbackTier)
                : data.path("kycTier").asInt(fallbackTier);

        return CreateAccountResponse.builder()
                .accountNumber(accountNumber)
                .bankCode(firstNonBlank(firstText(data, "bankCode", "bank_code"), properties.defaultBankCode()))
                .bankName(firstNonBlank(firstText(data, "bankName", "bank_name"), properties.defaultBankName()))
                .externalAccountId(firstText(data, "externalAccountId", "accountId", "account_id", "id"))
                .externalCustomerId(firstText(data, "externalCustomerId", "customerId", "customer_id", "cif"))
                .identityId(firstText(data, "identityId", "kycVerificationId", "verificationReference"))
                .tierLevel(tierLevel)
                .metadataJson(null)
                .build();
    }

    @Override
    public NameEnquiryResponse resolveAccountName(NameEnquiryRequest request) {
        log.info("[OREBAN-CBS] Performing destination bank name enquiry.");

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("bankCode", request.bankCode());
        payload.put("accountNumber", request.accountNumber());

        JsonNode data = unwrapData(postJson(properties.nameEnquiryPath(), payload, false));
        String accountName = firstText(data, "accountName", "account_name");
        if (StringUtils.isBlank(accountName)) {
            throw new BankingProviderException("Oreban CBS could not resolve destination account name.");
        }

        return NameEnquiryResponse.builder()
                .bankCode(firstNonBlank(firstText(data, "bankCode", "bank_code"), request.bankCode()))
                .bankName(firstText(data, "bankName", "bank_name"))
                .accountNumber(firstNonBlank(firstText(data, "accountNumber", "account_number"), request.accountNumber()))
                .accountName(accountName)
                .bvnMasked(firstText(data, "bvnMasked", "bvn_masked"))
                .kycLevel(firstText(data, "kycLevel", "kyc_level"))
                .sessionId(firstText(data, "sessionId", "session_id"))
                .build();
    }

    @Override
    public ProviderTransferResponse executeTransfer(ProviderTransferRequest request) {
        log.info("[OREBAN-CBS] Dispatching interbank transfer ref={} amountMinor={}",
                request.reference(), request.amountMinor());

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("idempotencyKey", request.idempotencyKey());
        payload.put("reference", request.reference());
        payload.put("sourceAccountNumber", request.sourceAccountNumber());
        if (StringUtils.isNotBlank(request.sourceExternalAccountId())) {
            payload.put("sourceExternalAccountId", request.sourceExternalAccountId());
        }
        payload.put("destinationBankCode", request.destinationBankCode());
        payload.put("destinationAccountNumber", request.destinationAccountNumber());
        if (StringUtils.isNotBlank(request.destinationAccountName())) {
            payload.put("destinationAccountName", request.destinationAccountName());
        }
        payload.put("amountMinor", request.amountMinor());
        payload.put("amount", BigDecimal.valueOf(request.amountMinor(), 2));
        payload.put("currency", StringUtils.defaultIfBlank(request.currency(), "NGN"));
        payload.put("narration", request.narration());

        JsonNode root = postJson(properties.transferPath(), payload, false);
        return mapTransferResponse(root, request.reference());
    }

    @Override
    public ProviderTransferResponse getTransferStatus(String reference) {
        log.info("[OREBAN-CBS] Querying transfer status ref={}", reference);
        String resolvedPath = properties.transferStatusPath().replace("{reference}", reference);
        JsonNode root = getJson(resolvedPath);
        return mapTransferResponse(root, reference);
    }

    @Override
    public ProviderCardIssueResponse issueCard(ProviderCardIssueRequest request) {
        log.info("[OREBAN-CBS] Requesting {} {} card issuance", request.cardBrand(), request.cardType());

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("customerId", request.customerId());
        if (StringUtils.isNotBlank(request.externalCustomerId())) {
            payload.put("externalCustomerId", request.externalCustomerId());
        }
        if (StringUtils.isNotBlank(request.externalAccountId())) {
            payload.put("externalAccountId", request.externalAccountId());
        }
        payload.put("accountNumber", request.accountNumber());
        payload.put("cardBrand", request.cardBrand());
        payload.put("cardType", request.cardType());
        payload.put("cardholderName", request.cardholderName());
        payload.put("dailyLimitMinor", request.dailyLimitMinor());
        payload.put("currency", StringUtils.defaultIfBlank(request.currency(), "NGN"));

        JsonNode data = unwrapData(postJson(properties.cardIssuePath(), payload, false));
        String maskedPan = firstText(data, "maskedPan", "masked_pan");
        if (StringUtils.isBlank(maskedPan)) {
            throw new BankingProviderException("Oreban CBS returned invalid card metadata.");
        }

        return ProviderCardIssueResponse.builder()
                .externalCardId(firstText(data, "externalCardId", "cardId", "id"))
                .maskedPan(maskedPan)
                .expiryMonth(data.path("expiryMonth").asInt(12))
                .expiryYear(data.path("expiryYear").asInt(2030))
                .status(firstNonBlank(firstText(data, "status"), "ACTIVE").toUpperCase())
                .build();
    }

    @Override
    public KycOnboardingSyncResponse syncCustomerKyc(KycOnboardingSyncRequest request) {
        log.info("[OREBAN-CBS] Synchronizing tier {} KYC submission for customer ID {}",
                request.requestedTier(), request.customerId());

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("customerId", request.customerId());
        payload.put("phone", request.phone());
        payload.put("email", request.email());
        payload.put("firstName", request.firstName());
        payload.put("lastName", request.lastName());
        if (StringUtils.isNotBlank(request.bvnOrNin())) {
            payload.put("identityNumber", request.bvnOrNin().trim());
        }
        payload.put("requestedTier", request.requestedTier());
        if (StringUtils.isNotBlank(request.documentType())) {
            payload.put("documentType", request.documentType());
        }
        if (StringUtils.isNotBlank(request.documentUrl())) {
            payload.put("documentUrl", request.documentUrl());
        }

        JsonNode data = unwrapData(postJson(properties.kycSyncPath(), payload, true));
        return KycOnboardingSyncResponse.builder()
                .externalCustomerId(firstText(data, "externalCustomerId", "customerId", "cif"))
                .status(firstNonBlank(firstText(data, "status"), "PENDING_REVIEW").toUpperCase())
                .approvedTier(data.path("approvedTier").asInt(request.requestedTier()))
                .verificationReference(firstText(data, "verificationReference", "reference", "id"))
                .message(firstNonBlank(firstText(data, "message"), "KYC submitted to Oreban CBS."))
                .build();
    }

    private ProviderTransferResponse mapTransferResponse(JsonNode root, String fallbackRef) {
        JsonNode data = unwrapData(root);
        String status = firstNonBlank(firstText(data, "status"), "PROCESSING").toUpperCase();
        String externalRef = firstNonBlank(firstText(data, "externalReference", "reference", "transactionId", "id"), fallbackRef);
        String sessionId = firstText(data, "sessionId", "session_id", "nibssSessionId");
        long feeMinor = data.has("feeMinor") ? data.path("feeMinor").asLong(0L)
                : data.has("fee") ? BigDecimal.valueOf(data.path("fee").asDouble(0.0)).movePointRight(2).longValue() : 0L;

        return ProviderTransferResponse.builder()
                .status(status)
                .externalReference(externalRef)
                .sessionId(sessionId)
                .feeMinor(Math.max(0L, feeMinor))
                .responseCode(firstText(data, "responseCode", "response_code"))
                .message(firstNonBlank(firstText(data, "message"), firstText(root, "message")))
                .rawPayload(null)
                .build();
    }

    private JsonNode postJson(String path, Map<String, Object> payload, boolean identityValidationErrors) {
        ensureConfigured();
        try {
            String responseStr = orebanRestClient.post()
                    .uri(path)
                    .contentType(MediaType.APPLICATION_JSON)
                    .headers(applyAuthHeaders())
                    .body(payload)
                    .retrieve()
                    .onStatus(HttpStatusCode::is4xxClientError, (req, resp) -> {
                        resp.getBody().readAllBytes();
                        log.warn("[OREBAN-CBS] Upstream 4xx error on {}", path);
                        if (identityValidationErrors) {
                            throw new IdentityVerificationFailedException(
                                    "Oreban CBS rejected identity details during verification.");
                        }
                        throw new BankingProviderException("Oreban CBS rejected the banking request.");
                    })
                    .onStatus(HttpStatusCode::is5xxServerError, (req, resp) -> {
                        resp.getBody().readAllBytes();
                        log.error("[OREBAN-CBS] Upstream 5xx error on {}", path);
                        throw new BankingProviderException("Oreban CBS is temporarily unavailable.");
                    })
                    .body(String.class);

            return parseResponseTree(responseStr);
        } catch (IdentityVerificationFailedException | BankingProviderException ex) {
            throw ex;
        } catch (Exception ex) {
            log.error("[OREBAN-CBS] Transport error calling {} ({})", path, ex.getClass().getSimpleName());
            throw new BankingProviderException("Failed to communicate with Oreban CBS.", ex);
        }
    }

    private JsonNode getJson(String path) {
        ensureConfigured();
        try {
            String responseStr = orebanRestClient.get()
                    .uri(path)
                    .headers(applyAuthHeaders())
                    .retrieve()
                    .onStatus(HttpStatusCode::isError, (req, resp) -> {
                        resp.getBody().readAllBytes();
                        log.warn("[OREBAN-CBS] Upstream error on GET {}", path);
                        throw new BankingProviderException("Oreban CBS status lookup failed.");
                    })
                    .body(String.class);
            return parseResponseTree(responseStr);
        } catch (BankingProviderException ex) {
            throw ex;
        } catch (Exception ex) {
            log.error("[OREBAN-CBS] Transport error calling GET {} ({})", path, ex.getClass().getSimpleName());
            throw new BankingProviderException("Failed to query Oreban CBS.", ex);
        }
    }

    private JsonNode parseResponseTree(String responseStr) throws Exception {
        if (StringUtils.isBlank(responseStr)) {
            throw new BankingProviderException("Oreban CBS returned an empty response body.");
        }
        return objectMapper.readTree(responseStr);
    }

    private Consumer<HttpHeaders> applyAuthHeaders() {
        return headers -> {
            if (StringUtils.isNotBlank(properties.apiKey())) {
                headers.set("X-Api-Key", properties.apiKey().trim());
                headers.setBearerAuth(properties.apiKey().trim());
            }
            if (StringUtils.isNotBlank(properties.clientId())) {
                headers.set("X-Client-Id", properties.clientId().trim());
            }
        };
    }

    private void ensureConfigured() {
        if (StringUtils.isBlank(properties.baseUrl()) || StringUtils.isBlank(properties.apiKey())) {
            throw new BankingProviderException(
                    "Oreban CBS integration is not configured yet. Set OREBAN_BASE_URL and OREBAN_API_KEY.");
        }
    }

    private JsonNode unwrapData(JsonNode root) {
        if (root != null && root.has("data") && root.get("data").isObject()) {
            return root.get("data");
        }
        return root;
    }

    private String firstText(JsonNode node, String... keys) {
        if (node == null) {
            return null;
        }
        for (String key : keys) {
            if (node.has(key) && !node.get(key).isNull()) {
                String val = node.get(key).asText();
                if (StringUtils.isNotBlank(val)) {
                    return val.trim();
                }
            }
        }
        return null;
    }

    private String firstNonBlank(String primary, String fallback) {
        return StringUtils.isNotBlank(primary) ? primary : fallback;
    }
}
