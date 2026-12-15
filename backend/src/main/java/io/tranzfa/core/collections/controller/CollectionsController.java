package io.tranzfa.core.collections.controller;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.collections.dto.CollectionPayRequest;
import io.tranzfa.core.collections.dto.CollectionValidateRequest;
import io.tranzfa.core.collections.service.CollectionsService;
import io.tranzfa.core.common.dto.ApiResponse;
import io.tranzfa.core.common.util.SecurityUtil;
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
@RequestMapping("/api/v1/collections")
@RequiredArgsConstructor
@SecurityRequirement(name = "BearerAuth")
@Tag(name = "Gov, Tax & Collections", description = "Remita RRR, Federal/State taxes, Education e-PINs, Travel & Entertainment collections")
public class CollectionsController {

    private final CollectionsService collectionsService;
    private final SecurityUtil securityUtil;

    @GetMapping("/catalog")
    @Operation(summary = "List supported Gov, Tax, Education, Travel & Lifestyle billers")
    public ResponseEntity<ApiResponse<Map<String, Object>>> getCatalog() {
        securityUtil.getAuthenticatedIdentity();
        return ResponseEntity.ok(ApiResponse.success("Collections catalog retrieved", collectionsService.getCatalog()));
    }

    @PostMapping("/validate")
    @Operation(summary = "Validate RRR invoice, TIN, or student/booking reference")
    public ResponseEntity<ApiResponse<Map<String, Object>>> validateReference(
            @Valid @RequestBody CollectionValidateRequest request) {
        securityUtil.getAuthenticatedIdentity();
        return ResponseEntity.ok(ApiResponse.success("Reference validated", collectionsService.validateReference(request)));
    }

    @PostMapping("/pay")
    @Operation(summary = "Execute collection payment and persist receipt token")
    public ResponseEntity<ApiResponse<Map<String, Object>>> payCollection(
            @Valid @RequestBody CollectionPayRequest request) {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        return ResponseEntity.ok(ApiResponse.success("Collection payment successful",
                collectionsService.payCollection(customer, request)));
    }

    @GetMapping("/history")
    @Operation(summary = "List past Gov, Tax & Lifestyle collection payments")
    public ResponseEntity<ApiResponse<List<Map<String, Object>>>> getHistory() {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        return ResponseEntity.ok(ApiResponse.success("Collection history retrieved",
                collectionsService.getHistory(customer.getId())));
    }
}
