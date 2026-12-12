package io.tranzfa.core.banking.provider;

import io.tranzfa.core.banking.provider.adapter.MockBankingProvider;
import io.tranzfa.core.banking.provider.adapter.OrebanBankingProvider;
import io.tranzfa.core.config.CbsProperties;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.mock.env.MockEnvironment;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class BankingProviderConfigurationTest {

    @Mock private OrebanBankingProvider orebanBankingProvider;
    @Mock private MockBankingProvider mockBankingProvider;
    @Mock private ObjectProvider<MockBankingProvider> mockProviderWrapper;

    private final BankingProviderConfiguration config = new BankingProviderConfiguration();

    @Test
    @DisplayName("Should select OrebanBankingProvider by default when CBS provider is oreban")
    void shouldSelectOrebanProvider() {
        MockEnvironment env = new MockEnvironment();
        env.setActiveProfiles("dev");
        CbsProperties cbs = new CbsProperties("oreban", true, true, false, true);

        CoreBankingProvider selected = config.coreBankingProvider(
                cbs, env, orebanBankingProvider, mockProviderWrapper);

        assertThat(selected).isSameAs(orebanBankingProvider);
    }

    @Test
    @DisplayName("Should allow MockBankingProvider only when local profile is active")
    void shouldAllowMockOnlyInLocalProfile() {
        MockEnvironment prodEnv = new MockEnvironment();
        prodEnv.setActiveProfiles("prod");
        CbsProperties cbsMock = new CbsProperties("mock", true, true, true, true);

        when(mockProviderWrapper.getIfAvailable()).thenReturn(mockBankingProvider);
        assertThatThrownBy(() -> config.coreBankingProvider(
                cbsMock, prodEnv, orebanBankingProvider, mockProviderWrapper))
                .isInstanceOf(IllegalStateException.class)
                .hasMessageContaining("local");

        MockEnvironment localEnv = new MockEnvironment();
        localEnv.setActiveProfiles("local");
        CoreBankingProvider selected = config.coreBankingProvider(
                cbsMock, localEnv, orebanBankingProvider, mockProviderWrapper);
        assertThat(selected).isSameAs(mockBankingProvider);
    }
}
