package io.tranzfa.core.vtu.controller;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.common.util.SecurityUtil;
import io.tranzfa.core.vtu.dto.VtuPurchaseRequest;
import io.tranzfa.core.vtu.dto.VtuVerifyRequest;
import io.tranzfa.core.vtu.service.VtuProxyService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

@RestController
@RequestMapping("/api/v1/vtu")
@RequiredArgsConstructor
@SecurityRequirement(name = "BearerAuth")
@Tag(name = "VTU & Bill Payments", description = "Authenticated server-side Pairgate bill payment proxy and customer ledger debiting")
public class VtuController {

    private final VtuProxyService vtuProxyService;
    private final SecurityUtil securityUtil;

    @GetMapping("/providers")
    @Operation(summary = "List VTU bill providers by category")
    public ResponseEntity<Map<String, Object>> getProviders(@RequestParam String category) {
        securityUtil.getAuthenticatedIdentity();
        return ResponseEntity.ok(vtuProxyService.fetchProviders(category));
    }

    @GetMapping("/packages")
    @Operation(summary = "List data or cable TV packages for a provider")
    public ResponseEntity<Map<String, Object>> getPackages(
            @RequestParam String category,
            @RequestParam String providerCode) {
        securityUtil.getAuthenticatedIdentity();
        return ResponseEntity.ok(vtuProxyService.fetchPackages(category, providerCode));
    }

    @PostMapping("/verify")
    @Operation(summary = "Verify electricity meter or cable smartcard subscriber name")
    public ResponseEntity<Map<String, Object>> verifyCustomer(@Valid @RequestBody VtuVerifyRequest request) {
        securityUtil.getAuthenticatedIdentity();
        return ResponseEntity.ok(vtuProxyService.verifyCustomer(request));
    }

    @PostMapping("/purchase")
    @Operation(summary = "Purchase airtime, data, electricity, or cable TV")
    public ResponseEntity<Map<String, Object>> purchase(@Valid @RequestBody VtuPurchaseRequest request) {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        return ResponseEntity.ok(vtuProxyService.purchase(customer, request));
    }
}
