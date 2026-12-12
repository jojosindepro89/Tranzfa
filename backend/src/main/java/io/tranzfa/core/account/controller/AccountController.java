package io.tranzfa.core.account.controller;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import io.tranzfa.core.account.dto.OpenAccountRequest;
import io.tranzfa.core.account.repository.AccountRepository;
import io.tranzfa.core.account.service.AccountService;
import io.tranzfa.core.audit.service.AuditService;
import io.tranzfa.core.auth.dto.UserProfileResponse;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.model.enums.KycTier;
import io.tranzfa.core.auth.repository.CustomerRepository;
import io.tranzfa.core.auth.service.AuthHelper;
import io.tranzfa.core.auth.service.CustomerNotificationService;
import io.tranzfa.core.common.dto.ApiResponse;
import io.tranzfa.core.common.util.SecurityUtil;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.apache.commons.lang3.StringUtils;
import org.springframework.http.ResponseEntity;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/accounts")
@RequiredArgsConstructor
@SecurityRequirement(name = "BearerAuth")
@Tag(name = "Bank Accounts", description = "Deferred NUBAN provisioning via Oreban CBS for already-registered customers")
public class AccountController {

    private final SecurityUtil securityUtil;
    private final AccountRepository accountRepository;
    private final AccountService accountService;
    private final CustomerRepository customerRepository;
    private final AuthHelper authHelper;
    private final CustomerNotificationService customerNotificationService;
    private final AuditService auditService;

    @PostMapping("/open")
    @Transactional
    @Operation(summary = "Provision primary NGN bank account via active CBS (Oreban) without re-registering")
    public ResponseEntity<ApiResponse<UserProfileResponse>> openPrimaryAccount(
            @Valid @RequestBody(required = false) OpenAccountRequest request) {
        Customer customer = securityUtil.getAuthenticatedCustomer();
        var existing = accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(customer.getId(), "NGN");
        if (existing.isPresent()) {
            return ResponseEntity.ok(ApiResponse.success(
                    "Primary bank account is already active",
                    authHelper.buildUserProfile(customer.getIdentity())));
        }

        String dob = request != null ? request.getDateOfBirth() : null;
        String bvnOrNin = request != null ? request.getBvnOrNin() : null;

        if (StringUtils.isNotBlank(bvnOrNin) && customer.getKycTier() == KycTier.TIER_1) {
            customer.setKycTier(KycTier.TIER_2);
            customerRepository.save(customer);
        }

        var account = accountService.createAccount(customer, dob, bvnOrNin);
        customerNotificationService.publish(customer.getIdentity(),
                "Bank Account Activated",
                "Your NGN NUBAN account has been generated and activated.",
                "account");
        auditService.record(customer.getIdentity().getId(), "ACCOUNT_OPENED", "ACCOUNT",
                account.getAccountNumber(), "Provisioned via CBS after onboarding.");

        return ResponseEntity.ok(ApiResponse.success(
                "Bank account provisioned successfully",
                authHelper.buildUserProfile(customer.getIdentity())));
    }
}
