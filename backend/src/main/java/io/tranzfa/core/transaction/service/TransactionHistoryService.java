package io.tranzfa.core.transaction.service;

import io.tranzfa.core.account.model.entity.Account;
import io.tranzfa.core.account.repository.AccountRepository;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.common.exception.ResourceNotFoundException;
import io.tranzfa.core.common.util.CodeGenerationUtil;
import io.tranzfa.core.transaction.dto.RecordActivityRequest;
import io.tranzfa.core.transaction.model.entity.BankTransaction;
import io.tranzfa.core.transaction.repository.BankTransactionRepository;
import lombok.RequiredArgsConstructor;
import org.apache.commons.lang3.StringUtils;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Service
@RequiredArgsConstructor
public class TransactionHistoryService {

    private final BankTransactionRepository bankTransactionRepository;
    private final AccountRepository accountRepository;

    @Transactional(readOnly = true)
    public List<Map<String, Object>> listRecentTransactions(Customer customer) {
        return bankTransactionRepository.findTop50ByCustomerIdOrderByCreatedOnDesc(customer.getId())
                .stream()
                .map(this::toMap)
                .toList();
    }

    /**
     * Persists a non-monetary app activity entry (such as an issued business invoice)
     * so it appears in Home Recent Activity across sessions without modifying balances.
     */
    @Transactional
    public Map<String, Object> recordNonMonetaryActivity(Customer customer, RecordActivityRequest request) {
        String currency = StringUtils.defaultIfBlank(request.getCurrency(), "NGN").trim().toUpperCase();
        Account account = accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(customer.getId(), currency)
                .or(() -> accountRepository.findAllByCustomerId(customer.getId()).stream().findFirst())
                .orElseThrow(() -> new ResourceNotFoundException("No active account found for activity log."));

        String cleanRef = StringUtils.defaultIfBlank(
                request.getReference(),
                "ACT-" + CodeGenerationUtil.generateNumericString(8)).trim();
        if (cleanRef.length() > 64) {
            cleanRef = cleanRef.substring(0, 64);
        }

        var existing = bankTransactionRepository.findByReference(cleanRef);
        if (existing.isPresent()) {
            return toMap(existing.get());
        }

        long amountMinor = BigDecimal.valueOf(Math.max(0.0, request.getAmount()))
                .setScale(2, RoundingMode.HALF_UP)
                .movePointRight(2)
                .longValue();

        String status = StringUtils.defaultIfBlank(request.getStatus(), "PENDING").trim().toUpperCase();
        if (!status.equals("COMPLETED") && !status.equals("PENDING") && !status.equals("PROCESSING")) {
            status = "PENDING";
        }

        BankTransaction saved = bankTransactionRepository.save(BankTransaction.builder()
                .reference(cleanRef)
                .idempotencyKey("ACT-" + cleanRef)
                .customer(customer)
                .account(account)
                .amount(amountMinor)
                .fee(0L)
                .currency(currency)
                .type("ACTIVITY")
                .category(StringUtils.left(StringUtils.defaultIfBlank(request.getCategory(), "INVOICE").trim().toUpperCase(), 32))
                .title(StringUtils.left(request.getTitle().trim(), 255))
                .narration(StringUtils.left(StringUtils.defaultString(request.getSubtitle()).trim(), 512))
                .status(status)
                .recipientName(StringUtils.left(StringUtils.defaultIfBlank(request.getRecipientName(), request.getTitle()).trim(), 255))
                .recipientBankCode("APP")
                .build());

        return toMap(saved);
    }

    private Map<String, Object> toMap(BankTransaction tx) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", tx.getId());
        m.put("reference", tx.getReference());
        m.put("title", tx.getTitle());
        m.put("narration", StringUtils.defaultString(tx.getNarration()));
        m.put("category", tx.getCategory());
        m.put("type", tx.getType());
        m.put("status", tx.getStatus());
        m.put("currency", tx.getCurrency());
        m.put("amount", BigDecimal.valueOf(tx.getAmount(), 2).doubleValue());
        m.put("fee", BigDecimal.valueOf(tx.getFee(), 2).doubleValue());
        m.put("isIncome", "CREDIT".equalsIgnoreCase(tx.getType()));
        m.put("recipientName", StringUtils.defaultString(tx.getRecipientName(), tx.getTitle()));
        m.put("recipientAccount", StringUtils.defaultString(tx.getRecipientAccount()));
        m.put("recipientBankCode", StringUtils.defaultString(tx.getRecipientBankCode()));
        m.put("recipientBankName", StringUtils.defaultString(tx.getRecipientBankName()));
        m.put("createdOn", tx.getCreatedOn() != null ? tx.getCreatedOn().toString() : null);
        return m;
    }
}
