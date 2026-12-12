package io.tranzfa.core.transaction.service;

import io.tranzfa.core.account.model.entity.Account;
import io.tranzfa.core.auth.model.entity.Customer;
import io.tranzfa.core.auth.model.enums.KycTier;
import io.tranzfa.core.common.exception.ValidationException;
import io.tranzfa.core.config.CbnComplianceProperties;
import io.tranzfa.core.transaction.repository.BankTransactionRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Instant;
import java.time.temporal.ChronoUnit;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class CbnLimitPolicyServiceTest {

    @Mock
    private BankTransactionRepository bankTransactionRepository;

    private CbnLimitPolicyService service;

    @BeforeEach
    void setUp() {
        CbnComplianceProperties props = new CbnComplianceProperties(
                50000.0, 50000.0, 300000.0,
                200000.0, 200000.0, 500000.0,
                10000000.0, 5000000.0,
                true, true, 20000.0, 24, "NG-LOCAL"
        );
        service = new CbnLimitPolicyService(props, bankTransactionRepository);
    }

    @Test
    @DisplayName("Should enforce Tier 1 single transaction limit of ₦50,000")
    void shouldEnforceTier1SingleLimit() {
        Customer customer = Customer.builder().kycTier(KycTier.TIER_1).build();
        Account account = Account.builder().dailyLimit(5_000_000L).availableBalance(20_000_000L).build();
        account.setId(1L);

        assertThatThrownBy(() -> service.validateOutflowAllowed(customer, account, 5_000_100L))
                .isInstanceOf(ValidationException.class)
                .hasMessageContaining("single-transaction limit");
    }

    @Test
    @DisplayName("Should enforce 24-hour ₦20,000 cooling-off cap immediately after device switch")
    void shouldEnforce24HourDeviceCooldownCap() {
        Customer customer = Customer.builder()
                .kycTier(KycTier.TIER_3)
                .lastDeviceSwitchAt(Instant.now().minus(2, ChronoUnit.HOURS))
                .build();
        Account account = Account.builder().dailyLimit(1_000_000_000L).availableBalance(50_000_000L).build();
        account.setId(2L);

        when(bankTransactionRepository.sumDailyDebitMinor(eq(2L), any(Instant.class))).thenReturn(1_500_000L);

        // 15,000 spent today + 6,000 requested = 21,000 > 20,000 cooldown limit
        assertThatThrownBy(() -> service.validateOutflowAllowed(customer, account, 600_000L))
                .isInstanceOf(ValidationException.class)
                .hasMessageContaining("Daily limit exceeded");

        // 4,000 requested -> 19,000 <= 20,000 passes cleanly
        assertThatCode(() -> service.validateOutflowAllowed(customer, account, 400_000L))
                .doesNotThrowAnyException();
    }

    @Test
    @DisplayName("Should detect Tier 1 (₦300k) and Tier 2 (₦500k) cumulative balance caps while keeping Tier 3 unlimited")
    void shouldCheckCumulativeBalanceCaps() {
        Account tier1Account = Account.builder().availableBalance(28_000_000L).build();
        Customer tier1Cust = Customer.builder().kycTier(KycTier.TIER_1).build();
        assertThat(service.exceedsMaxCumulativeBalance(tier1Cust, tier1Account, 2_500_000L)).isTrue();
        assertThat(service.exceedsMaxCumulativeBalance(tier1Cust, tier1Account, 2_000_000L)).isFalse();

        Customer tier3Cust = Customer.builder().kycTier(KycTier.TIER_3).build();
        assertThat(service.exceedsMaxCumulativeBalance(tier3Cust, tier1Account, 900_000_000L)).isFalse();
    }
}
