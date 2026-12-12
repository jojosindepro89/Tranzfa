package io.tranzfa.core.transfer.controller;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.common.dto.ApiResponse;
import io.tranzfa.core.common.util.SecurityUtil;
import io.tranzfa.core.transfer.dto.NameEnquiryApiRequest;
import io.tranzfa.core.transfer.dto.TransferRequest;
import io.tranzfa.core.transfer.dto.TransferResponse;
import io.tranzfa.core.transfer.service.TransferService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/v1/transfers")
@RequiredArgsConstructor
@SecurityRequirement(name = "BearerAuth")
@Tag(name = "Transfers & Name Enquiry", description = "CBN-compliant interbank name enquiry, transfers, and ledger history")
public class TransferController {

    private final TransferService transferService;
    private final SecurityUtil securityUtil;

    @PostMapping("/name-enquiry")
    @Operation(summary = "Resolve beneficiary account name via CBS / NIBSS NIP")
    public ResponseEntity<Map<String, Object>> nameEnquiry(@Valid @RequestBody NameEnquiryApiRequest request) {
        securityUtil.getAuthenticatedIdentity();
        return ResponseEntity.ok(transferService.resolveAccountName(request));
    }

    @PostMapping
    @Operation(summary = "Execute outbound transfer with idempotency and CBN limit enforcement")
    public ResponseEntity<ApiResponse<TransferResponse>> executeTransfer(
            @Valid @RequestBody TransferRequest request,
            @RequestHeader(value = "X-Transaction-Pin", required = false) String pinHeader) {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        TransferResponse response = transferService.executeTransfer(customer, request, pinHeader);
        HttpStatus status = "PROCESSING".equalsIgnoreCase(response.status()) || "PENDING".equalsIgnoreCase(response.status())
                ? HttpStatus.ACCEPTED
                : HttpStatus.OK;
        return ResponseEntity.status(status).body(ApiResponse.success(response.message(), response));
    }

    @GetMapping
    @Operation(summary = "List recent customer transfers and transactions")
    public ResponseEntity<ApiResponse<List<TransferResponse>>> listTransfers() {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        return ResponseEntity.ok(ApiResponse.success(
                "Transactions retrieved",
                transferService.listCustomerTransactions(customer.getId())));
    }
}
