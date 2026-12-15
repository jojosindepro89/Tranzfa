package io.tranzfa.core.support.controller;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.common.dto.ApiResponse;
import io.tranzfa.core.common.util.SecurityUtil;
import io.tranzfa.core.support.dto.DisputeCreateRequest;
import io.tranzfa.core.support.service.SupportService;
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
@RequestMapping("/api/v1/disputes")
@RequiredArgsConstructor
@SecurityRequirement(name = "BearerAuth")
@Tag(name = "Disputes", description = "Customer transaction dispute logging and tracking")
public class DisputeController {

    private final SupportService supportService;
    private final SecurityUtil securityUtil;

    @PostMapping
    @Operation(summary = "Log a transaction dispute ticket")
    public ResponseEntity<ApiResponse<Map<String, Object>>> createDispute(
            @Valid @RequestBody DisputeCreateRequest request) {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        return ResponseEntity.ok(ApiResponse.success("Dispute logged", supportService.createDispute(customer, request)));
    }

    @GetMapping
    @Operation(summary = "List customer dispute tickets")
    public ResponseEntity<ApiResponse<List<Map<String, Object>>>> listDisputes() {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        return ResponseEntity.ok(ApiResponse.success("Dispute tickets retrieved",
                supportService.listDisputes(customer.getId())));
    }
}
