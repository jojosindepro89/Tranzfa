package io.tranzfa.core.transaction.controller;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.common.util.SecurityUtil;
import io.tranzfa.core.transaction.dto.RecordActivityRequest;
import io.tranzfa.core.transaction.service.TransactionHistoryService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/v1/transactions")
@RequiredArgsConstructor
@SecurityRequirement(name = "BearerAuth")
@Tag(name = "Transactions & Activity", description = "Unified customer transaction history and recorded app activities")
public class TransactionController {

    private final TransactionHistoryService transactionHistoryService;
    private final SecurityUtil securityUtil;

    @GetMapping
    @Operation(summary = "List top 50 recent transactions across Naira, bills, global, crypto, and invoices")
    public ResponseEntity<Map<String, Object>> listRecent() {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        List<Map<String, Object>> items = transactionHistoryService.listRecentTransactions(customer);
        return ResponseEntity.ok(Map.of(
                "success", true,
                "transactions", items
        ));
    }

    @PostMapping("/activity")
    @Operation(summary = "Record a non-monetary app activity entry (such as generated invoices)")
    public ResponseEntity<Map<String, Object>> recordActivity(@Valid @RequestBody RecordActivityRequest request) {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        Map<String, Object> item = transactionHistoryService.recordNonMonetaryActivity(customer, request);
        return ResponseEntity.ok(Map.of(
                "success", true,
                "transaction", item
        ));
    }
}
