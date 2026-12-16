package io.tranzfa.core.global.controller;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.common.util.SecurityUtil;
import io.tranzfa.core.global.dto.FxConvertRequest;
import io.tranzfa.core.global.dto.FxQuoteRequest;
import io.tranzfa.core.global.dto.GlobalCardSpendRequest;
import io.tranzfa.core.global.dto.GlobalOfframpRequest;
import io.tranzfa.core.global.dto.GlobalTransferRequest;
import io.tranzfa.core.global.dto.GlobalWithdrawRequest;
import io.tranzfa.core.global.service.GlobalFinanceService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

@RestController
@RequestMapping({"/api/global", "/api/v1/global"})
@RequiredArgsConstructor
@SecurityRequirement(name = "BearerAuth")
@Tag(name = "Global USD, FX & Crypto", description = "Multi-currency wallets, FX quotes & swaps, global wires, and stablecoin custody")
public class GlobalFinanceController {

    private final GlobalFinanceService globalFinanceService;
    private final SecurityUtil securityUtil;

    @GetMapping("/dashboard")
    @Operation(summary = "Fetch Global USD, EUR, GBP & stablecoin dashboard balances")
    public ResponseEntity<Map<String, Object>> getDashboard() {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        return ResponseEntity.ok(globalFinanceService.getDashboard(customer));
    }

    @GetMapping("/account")
    @Operation(summary = "Fetch customer USD global receiving account details")
    public ResponseEntity<Map<String, Object>> getAccount() {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        return ResponseEntity.ok(globalFinanceService.getUsdAccount(customer));
    }

    @GetMapping("/assets")
    @Operation(summary = "List supported global currencies, networks, and active FX rates")
    public ResponseEntity<Map<String, Object>> getAssets() {
        securityUtil.getAuthenticatedIdentity();
        return ResponseEntity.ok(globalFinanceService.getAssetsAndNetworks());
    }

    @PostMapping("/quote")
    @Operation(summary = "Request a 60-second FX quote")
    public ResponseEntity<Map<String, Object>> requestQuote(@Valid @RequestBody FxQuoteRequest request) {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        return ResponseEntity.ok(globalFinanceService.createQuote(customer, request));
    }

    @PostMapping("/convert")
    @Operation(summary = "Execute an FX conversion against an active quote with PIN verification")
    public ResponseEntity<Map<String, Object>> convert(@Valid @RequestBody FxConvertRequest request) {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        return ResponseEntity.ok(globalFinanceService.executeConversion(customer, request));
    }

    @PostMapping("/transfer")
    @Operation(summary = "Execute an international USD/EUR/GBP wire or payout")
    public ResponseEntity<Map<String, Object>> transfer(@Valid @RequestBody GlobalTransferRequest request) {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        return ResponseEntity.ok(globalFinanceService.executeGlobalTransfer(customer, request));
    }

    @PostMapping("/deposit/address")
    @Operation(summary = "Generate or retrieve a digital asset deposit address")
    public ResponseEntity<Map<String, Object>> depositAddress(@RequestBody Map<String, String> payload) {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        String asset = payload != null ? payload.getOrDefault("asset", "USDC") : "USDC";
        String network = payload != null ? payload.getOrDefault("network", "solana") : "solana";
        return ResponseEntity.ok(globalFinanceService.getOrCreateDepositAddress(customer, asset, network));
    }

    @PostMapping("/withdraw")
    @Operation(summary = "Withdraw stablecoins on-chain")
    public ResponseEntity<Map<String, Object>> withdraw(@Valid @RequestBody GlobalWithdrawRequest request) {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        return ResponseEntity.ok(globalFinanceService.executeWithdrawal(customer, request));
    }

    @PostMapping("/offramp")
    @Operation(summary = "Instant 1-tap cash out from USD/EUR/GBP/USDC/USDT into NGN wallet or Nigerian bank")
    public ResponseEntity<Map<String, Object>> offramp(@Valid @RequestBody GlobalOfframpRequest request) {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        return ResponseEntity.ok(globalFinanceService.executeNairaOfframp(customer, request));
    }

    @PostMapping("/cards/spend")
    @Operation(summary = "Authorize card spend funded by USD or stablecoin wallet")
    public ResponseEntity<Map<String, Object>> cardSpend(@Valid @RequestBody GlobalCardSpendRequest request) {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        return ResponseEntity.ok(globalFinanceService.authorizeCardSpend(customer, request));
    }
}
