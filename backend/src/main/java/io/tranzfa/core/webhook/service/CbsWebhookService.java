package io.tranzfa.core.webhook.service;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import io.tranzfa.core.account.model.entity.Account;
import io.tranzfa.core.account.repository.AccountRepository;
import io.tranzfa.core.account.service.AccountService;
import io.tranzfa.core.audit.service.AuditService;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.model.enums.KycTier;
import io.tranzfa.core.auth.repository.CustomerRepository;
import io.tranzfa.core.auth.service.CustomerNotificationService;
import io.tranzfa.core.common.exception.UnauthorizedException;
import io.tranzfa.core.common.util.CodeGenerationUtil;
import io.tranzfa.core.config.OrebanProperties;
import io.tranzfa.core.kyc.model.entity.KycVerification;
import io.tranzfa.core.kyc.repository.KycVerificationRepository;
import io.tranzfa.core.transaction.model.entity.BankTransaction;
import io.tranzfa.core.transaction.model.entity.ExternalTransactionMapping;
import io.tranzfa.core.transaction.model.entity.LedgerEntry;
import io.tranzfa.core.transaction.repository.BankTransactionRepository;
import io.tranzfa.core.transaction.repository.ExternalTransactionMappingRepository;
import io.tranzfa.core.transaction.repository.LedgerEntryRepository;
import io.tranzfa.core.transaction.service.CbnLimitPolicyService;
import io.tranzfa.core.webhook.model.entity.WebhookEventLog;
import io.tranzfa.core.webhook.repository.WebhookEventLogRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.apache.commons.lang3.StringUtils;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.util.HexFormat;

/**
 * Verifies signed CBS webhook callbacks from Oreban CBS, deduplicates event IDs,
 * reconciles transfer settlement, inflows, CBN cumulative balance caps, and KYC upgrades.
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class CbsWebhookService {

    private final OrebanProperties orebanProperties;
    private final WebhookEventLogRepository webhookEventLogRepository;
    private final BankTransactionRepository bankTransactionRepository;
    private final ExternalTransactionMappingRepository externalTransactionMappingRepository;
    private final LedgerEntryRepository ledgerEntryRepository;
    private final AccountRepository accountRepository;
    private final CustomerRepository customerRepository;
    private final KycVerificationRepository kycVerificationRepository;
    private final AccountService accountService;
    private final CbnLimitPolicyService cbnLimitPolicyService;
    private final CustomerNotificationService customerNotificationService;
    private final AuditService auditService;
    private final ObjectMapper objectMapper;

    @Transactional
    public String handleWebhook(String provider, String rawPayload, String signatureHeader) {
        String normalizedProvider = StringUtils.defaultIfBlank(provider, "oreban").trim().toUpperCase();
        verifyHmacSignature(normalizedProvider, rawPayload, signatureHeader);

        JsonNode root;
        try {
            root = objectMapper.readTree(rawPayload);
        } catch (Exception ex) {
            throw new IllegalArgumentException("Malformed webhook JSON payload.");
        }

        String eventType = firstText(root, "event", "eventType", "type");
        if (StringUtils.isBlank(eventType)) {
            throw new IllegalArgumentException("Missing webhook event type.");
        }
        String eventId = firstText(root, "eventId", "id", "reference");
        if (StringUtils.isNotBlank(eventId)
                && webhookEventLogRepository.findByProviderAndEventId(normalizedProvider, eventId).isPresent()) {
            log.info("[WEBHOOK] Ignoring duplicate {} event {}", normalizedProvider, eventId);
            return "DUPLICATE_IGNORED";
        }

        WebhookEventLog logEntry = webhookEventLogRepository.save(WebhookEventLog.builder()
                .provider(normalizedProvider)
                .eventId(eventId)
                .eventType(eventType)
                .signature(signatureHeader)
                .payload(rawPayload)
                .processed(false)
                .retryCount(0)
                .build());

        try {
            JsonNode data = root.has("data") && root.get("data").isObject() ? root.get("data") : root;
            dispatchEvent(eventType.trim().toLowerCase(), data, normalizedProvider);
            logEntry.setProcessed(true);
            webhookEventLogRepository.save(logEntry);
            return "PROCESSED";
        } catch (Exception ex) {
            logEntry.setRetryCount(logEntry.getRetryCount() + 1);
            logEntry.setErrorMessage(StringUtils.left(ex.getMessage(), 500));
            webhookEventLogRepository.save(logEntry);
            throw ex;
        }
    }

    private void dispatchEvent(String eventType, JsonNode data, String provider) {
        if (eventType.contains("transfer.completed") || eventType.contains("transfer.success")) {
            reconcileTransferCompletion(data);
        } else if (eventType.contains("transfer.failed") || eventType.contains("transfer.reversed")) {
            reconcileTransferFailure(data);
        } else if (eventType.contains("account.credited") || eventType.contains("deposit") || eventType.contains("inflow")) {
            processInflowCredit(data, provider);
        } else if (eventType.contains("kyc.")) {
            processKycWebhook(eventType, data);
        } else {
            log.info("[WEBHOOK] Recorded unhandled {} event type {}", provider, eventType);
        }
    }

    private void reconcileTransferCompletion(JsonNode data) {
        String ref = firstText(data, "reference", "transactionReference", "clientReference");
        if (StringUtils.isBlank(ref)) return;

        bankTransactionRepository.findByReference(ref).ifPresent(tx -> {
            if ("COMPLETED".equalsIgnoreCase(tx.getStatus())) return;

            Account account = accountRepository.findByIdWithLock(tx.getAccount().getId()).orElse(null);
            if (account != null) {
                long totalDebit = tx.getAmount() + tx.getFee();
                account.setLedgerBalance(Math.max(0L, account.getLedgerBalance() - totalDebit));
                accountRepository.save(account);
            }
            tx.setStatus("COMPLETED");
            bankTransactionRepository.save(tx);

            String sessionId = firstText(data, "sessionId", "session_id");
            externalTransactionMappingRepository.findByTransactionId(tx.getId()).ifPresent(m -> {
                if (StringUtils.isNotBlank(sessionId)) m.setSessionId(sessionId);
                m.setResponseCode(firstText(data, "responseCode", "code"));
                m.setResponseMessage("Settled via CBS webhook");
                externalTransactionMappingRepository.save(m);
            });

            customerNotificationService.publish(tx.getCustomer().getIdentity(),
                    "Transfer Settled",
                    "Transfer " + ref + " has settled.",
                    "transaction");
            auditService.record(tx.getCustomer().getIdentity().getId(), "WEBHOOK_TRANSFER_COMPLETED",
                    "TRANSACTION", ref, "Settled via CBS callback.");
        });
    }

    private void reconcileTransferFailure(JsonNode data) {
        String ref = firstText(data, "reference", "transactionReference", "clientReference");
        if (StringUtils.isBlank(ref)) return;

        bankTransactionRepository.findByReference(ref).ifPresent(tx -> {
            if ("FAILED".equalsIgnoreCase(tx.getStatus()) || "REVERSED".equalsIgnoreCase(tx.getStatus())) return;

            Account account = accountRepository.findByIdWithLock(tx.getAccount().getId()).orElse(null);
            long totalDebit = tx.getAmount() + tx.getFee();
            if (account != null) {
                long before = account.getAvailableBalance();
                long after = before + totalDebit;
                account.setAvailableBalance(after);
                accountRepository.save(account);

                ledgerEntryRepository.save(LedgerEntry.builder()
                        .transaction(tx)
                        .account(account)
                        .entryType("CREDIT")
                        .amount(totalDebit)
                        .balanceBefore(before)
                        .balanceAfter(after)
                        .build());
            }

            tx.setStatus("FAILED");
            tx.setFailureReason(StringUtils.defaultIfBlank(firstText(data, "reason", "message"), "Reversed via CBS webhook"));
            bankTransactionRepository.save(tx);

            customerNotificationService.publish(tx.getCustomer().getIdentity(),
                    "Transfer Reversed",
                    "Transfer " + ref + " failed and funds were returned to your balance.",
                    "transaction");
            auditService.record(tx.getCustomer().getIdentity().getId(), "WEBHOOK_TRANSFER_REVERSED",
                    "TRANSACTION", ref, "Reversal credited back to available balance.");
        });
    }

    private void processInflowCredit(JsonNode data, String provider) {
        String accountNumber = firstText(data, "accountNumber", "account_number", "nuban");
        long amountMinor = extractAmountMinor(data);
        if (StringUtils.isBlank(accountNumber) || amountMinor <= 0) {
            return;
        }

        Account account = accountRepository.findByAccountNumberWithLock(accountNumber).orElse(null);
        if (account == null) {
            log.warn("[WEBHOOK] Inflow received for unknown NUBAN.");
            return;
        }

        Customer customer = account.getCustomer();
        String ref = firstNonBlank(firstText(data, "reference", "transactionReference"), "IN-" + CodeGenerationUtil.generateNumericString(10));
        String idempotency = "cbshook:" + provider + ":" + ref;
        if (bankTransactionRepository.findByIdempotencyKey(idempotency).isPresent()) {
            return;
        }

        boolean exceedsTierCap = cbnLimitPolicyService.exceedsMaxCumulativeBalance(customer, account, amountMinor);
        String txStatus = exceedsTierCap ? "PENDING_REVIEW" : "COMPLETED";

        long availBefore = account.getAvailableBalance();
        if (!exceedsTierCap) {
            account.setAvailableBalance(availBefore + amountMinor);
            account.setLedgerBalance(account.getLedgerBalance() + amountMinor);
            accountRepository.save(account);
        } else {
            account.setLedgerBalance(account.getLedgerBalance() + amountMinor);
            accountRepository.save(account);
        }

        BankTransaction tx = bankTransactionRepository.save(BankTransaction.builder()
                .reference(ref)
                .idempotencyKey(idempotency)
                .customer(customer)
                .account(account)
                .amount(amountMinor)
                .fee(0L)
                .currency(account.getCurrency())
                .type("CREDIT")
                .category("INFLOW")
                .title(exceedsTierCap ? "Incoming Deposit (Tier Cap Review)" : "Incoming Transfer")
                .narration(StringUtils.defaultIfBlank(firstText(data, "narration", "description"), "Inbound NIBSS deposit"))
                .status(txStatus)
                .recipientName(firstText(data, "senderName", "originatorName"))
                .recipientAccount(firstText(data, "senderAccount", "originatorAccount"))
                .recipientBankCode(firstText(data, "senderBankCode", "originatorBankCode"))
                .build());

        if (!exceedsTierCap) {
            ledgerEntryRepository.save(LedgerEntry.builder()
                    .transaction(tx)
                    .account(account)
                    .entryType("CREDIT")
                    .amount(amountMinor)
                    .balanceBefore(availBefore)
                    .balanceAfter(account.getAvailableBalance())
                    .build());
        }

        String msg = exceedsTierCap
                ? "An incoming deposit is pending KYC tier upgrade review per CBN balance limits."
                : String.format("Your account was credited with ₦%,.2f.", BigDecimal.valueOf(amountMinor, 2));
        customerNotificationService.publish(customer.getIdentity(),
                exceedsTierCap ? "Deposit Held for KYC Tier Upgrade" : "Account Credited",
                msg,
                "transaction");
        auditService.record(customer.getIdentity().getId(), "WEBHOOK_INFLOW_" + txStatus,
                "TRANSACTION", ref, "Inflow processed; tierCapExceeded=" + exceedsTierCap);
    }

    private void processKycWebhook(String eventType, JsonNode data) {
        Long customerId = data.has("customerId") && data.get("customerId").canConvertToLong()
                ? data.get("customerId").asLong()
                : null;
        Customer resolved = customerId != null
                ? customerRepository.findById(customerId).orElse(null)
                : null;
        if (resolved == null && data.has("phone")) {
            resolved = customerRepository.findByPhone(data.get("phone").asText()).orElse(null);
        }
        if (resolved == null) return;
        final Customer customer = resolved;

        boolean approved = eventType.contains("approved") || eventType.contains("upgraded");
        int tierLevel = data.path("tierLevel").asInt(approved ? 3 : customer.getKycTier().getTierLevel());
        KycTier newTier = KycTier.fromLevel(tierLevel);

        KycVerification verification = kycVerificationRepository.findTopByCustomerIdOrderByTierLevelDesc(customer.getId())
                .orElseGet(() -> KycVerification.builder()
                        .customer(customer)
                        .tierLevel(tierLevel)
                        .build());

        verification.setStatus(approved ? "APPROVED" : "REJECTED");
        verification.setReviewedAt(Instant.now());
        if (!approved) {
            verification.setRejectionReason(StringUtils.defaultIfBlank(firstText(data, "reason", "message"), "Rejected by CBS KYC verification"));
        }
        kycVerificationRepository.save(verification);

        if (approved) {
            customer.setKycTier(newTier);
            customerRepository.save(customer);
            accountService.updateDailyLimits(customer.getId(), newTier);
        }

        customerNotificationService.publish(customer.getIdentity(),
                approved ? "KYC Tier Updated" : "KYC Verification Update",
                approved ? "Your account has been upgraded to " + newTier.name() + "." : "KYC review requires your attention.",
                "security");
        auditService.record(customer.getIdentity().getId(), "WEBHOOK_KYC_" + (approved ? "APPROVED" : "REJECTED"),
                "KYC_VERIFICATION", String.valueOf(verification.getId()), "Updated via CBS webhook");
    }

    public void verifyHmacSignature(String provider, String payload, String signatureHeader) {
        String secret = orebanProperties.webhookSecret();

        if (StringUtils.isBlank(secret)) {
            throw new UnauthorizedException("Webhook signing secret is not configured for provider " + provider + ".");
        }
        if (StringUtils.isBlank(signatureHeader)) {
            throw new UnauthorizedException("Missing webhook HMAC signature header.");
        }

        String normalizedSig = signatureHeader.trim();
        if (normalizedSig.startsWith("sha256=")) {
            normalizedSig = normalizedSig.substring(7);
        }

        try {
            Mac hmac = Mac.getInstance("HmacSHA256");
            hmac.init(new SecretKeySpec(secret.trim().getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
            String expectedHex = HexFormat.of().formatHex(hmac.doFinal(payload.getBytes(StandardCharsets.UTF_8)));

            boolean valid = MessageDigest.isEqual(
                    expectedHex.toLowerCase().getBytes(StandardCharsets.UTF_8),
                    normalizedSig.toLowerCase().getBytes(StandardCharsets.UTF_8));
            if (!valid) {
                throw new UnauthorizedException("Invalid webhook HMAC signature.");
            }
        } catch (UnauthorizedException ex) {
            throw ex;
        } catch (Exception ex) {
            throw new UnauthorizedException("Webhook signature verification failed.");
        }
    }

    private long extractAmountMinor(JsonNode data) {
        if (data.has("amountMinor")) {
            return data.path("amountMinor").asLong(0L);
        }
        if (data.has("amount")) {
            double major = data.path("amount").asDouble(0.0);
            return BigDecimal.valueOf(major).movePointRight(2).longValue();
        }
        return 0L;
    }

    private String firstText(JsonNode node, String... keys) {
        if (node == null) return null;
        for (String key : keys) {
            if (node.has(key) && !node.get(key).isNull()) {
                String val = node.get(key).asText();
                if (StringUtils.isNotBlank(val)) return val.trim();
            }
        }
        return null;
    }

    private String firstNonBlank(String primary, String fallback) {
        return StringUtils.isNotBlank(primary) ? primary : fallback;
    }
}
