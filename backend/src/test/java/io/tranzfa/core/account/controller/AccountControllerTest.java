package io.tranzfa.core.account.controller;

import io.tranzfa.core.account.dto.OpenAccountRequest;
import io.tranzfa.core.account.model.entity.Account;
import io.tranzfa.core.account.repository.AccountRepository;
import io.tranzfa.core.account.service.AccountService;
import io.tranzfa.core.audit.service.AuditService;
import io.tranzfa.core.auth.dto.UserProfileResponse;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.model.entity.Identity;
import io.tranzfa.core.auth.model.enums.KycTier;
import io.tranzfa.core.auth.repository.CustomerRepository;
import io.tranzfa.core.auth.service.AuthHelper;
import io.tranzfa.core.auth.service.CustomerNotificationService;
import io.tranzfa.core.common.util.SecurityUtil;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class AccountControllerTest {

    @Mock private SecurityUtil securityUtil;
    @Mock private AccountRepository accountRepository;
    @Mock private AccountService accountService;
    @Mock private CustomerRepository customerRepository;
    @Mock private AuthHelper authHelper;
    @Mock private CustomerNotificationService customerNotificationService;
    @Mock private AuditService auditService;

    private AccountController controller;
    private Identity identity;
    private Customer customer;

    @BeforeEach
    void setUp() {
        controller = new AccountController(
                securityUtil, accountRepository, accountService,
                customerRepository, authHelper, customerNotificationService, auditService);
        identity = Identity.builder().publicId("id_1").build();
        identity.setId(1L);
        customer = Customer.builder().identity(identity).kycTier(KycTier.TIER_1).build();
        customer.setId(10L);
    }

    @Test
    @DisplayName("Should provision bank account later for an already-registered customer without re-registering")
    void shouldOpenPrimaryAccountLater() {
        when(securityUtil.getAuthenticatedCustomer()).thenReturn(customer);
        when(accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(10L, "NGN")).thenReturn(Optional.empty());
        Account created = Account.builder().accountNumber("3099887766").customer(customer).build();
        when(accountService.createAccount(customer, "1998-05-12", "22233344455")).thenReturn(created);
        when(authHelper.buildUserProfile(identity)).thenReturn(
                UserProfileResponse.builder().primaryAccountNumber("3099887766").kycTier(KycTier.TIER_2).build());

        var res = controller.openPrimaryAccount(OpenAccountRequest.builder()
                .dateOfBirth("1998-05-12")
                .bvnOrNin("22233344455")
                .build());

        assertThat(res.getBody().data().getPrimaryAccountNumber()).isEqualTo("3099887766");
        assertThat(customer.getKycTier()).isEqualTo(KycTier.TIER_2);
        verify(auditService).record(eq(1L), eq("ACCOUNT_OPENED"), eq("ACCOUNT"), eq("3099887766"), any());
    }

    @Test
    @DisplayName("Should return existing account idempotently if already provisioned")
    void shouldReturnExistingAccountIdempotently() {
        when(securityUtil.getAuthenticatedCustomer()).thenReturn(customer);
        when(accountRepository.findFirstByCustomerIdAndCurrencyOrderByIdAsc(10L, "NGN"))
                .thenReturn(Optional.of(Account.builder().accountNumber("3099887766").build()));
        when(authHelper.buildUserProfile(identity)).thenReturn(
                UserProfileResponse.builder().primaryAccountNumber("3099887766").build());

        var res = controller.openPrimaryAccount(null);

        assertThat(res.getBody().data().getPrimaryAccountNumber()).isEqualTo("3099887766");
        verify(accountService, never()).createAccount(any(), any(), any());
    }
}
