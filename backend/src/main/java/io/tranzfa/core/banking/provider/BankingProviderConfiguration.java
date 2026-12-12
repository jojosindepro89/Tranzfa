package io.tranzfa.core.banking.provider;

import io.tranzfa.core.banking.provider.adapter.MockBankingProvider;
import io.tranzfa.core.banking.provider.adapter.OrebanBankingProvider;
import io.tranzfa.core.config.CbsProperties;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Primary;
import org.springframework.core.env.Environment;
import org.springframework.core.env.Profiles;

@Slf4j
@Configuration
public class BankingProviderConfiguration {

    @Bean
    @Primary
    public CoreBankingProvider coreBankingProvider(
            CbsProperties cbsProperties,
            Environment environment,
            OrebanBankingProvider orebanBankingProvider,
            ObjectProvider<MockBankingProvider> mockBankingProvider) {

        String configuredProvider = cbsProperties.provider() != null
                ? cbsProperties.provider().trim().toLowerCase()
                : "oreban";
        boolean isLocalProfile = environment.acceptsProfiles(Profiles.of("local"));

        if ("mock".equals(configuredProvider)) {
            MockBankingProvider mock = mockBankingProvider.getIfAvailable();
            if (mock == null || !isLocalProfile) {
                throw new IllegalStateException("Mock CBS provider may only be activated with the 'local' profile.");
            }
            log.info("Selecting MockBankingProvider for local development.");
            return mock;
        }

        if (!"oreban".equals(configuredProvider)) {
            throw new IllegalStateException("Unsupported CBS provider '" + configuredProvider + "'. Supported values: oreban, mock (local profile only).");
        }

        log.info("Selecting OrebanBankingProvider as active CoreBankingProvider.");
        return orebanBankingProvider;
    }
}
