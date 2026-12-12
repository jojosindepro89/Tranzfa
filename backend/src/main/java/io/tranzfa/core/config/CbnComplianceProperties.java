package io.tranzfa.core.config;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

@ConfigurationProperties(prefix = "app.banking.cbn")
public record CbnComplianceProperties(
        @DefaultValue("50000.0") double tier1DailyLimitNgn,
        @DefaultValue("50000.0") double tier1SingleLimitNgn,
        @DefaultValue("300000.0") double tier1MaxBalanceNgn,
        @DefaultValue("200000.0") double tier2DailyLimitNgn,
        @DefaultValue("200000.0") double tier2SingleLimitNgn,
        @DefaultValue("500000.0") double tier2MaxBalanceNgn,
        @DefaultValue("10000000.0") double tier3DailyLimitNgn,
        @DefaultValue("5000000.0") double tier3SingleLimitNgn,
        @DefaultValue("true") boolean enforceSingleActiveSession,
        @DefaultValue("true") boolean enforceDeviceSwitchCooldown,
        @DefaultValue("20000.0") double deviceSwitchCooldownLimitNgn,
        @DefaultValue("24") int deviceSwitchCooldownHours,
        @DefaultValue("NG-LOCAL") String dataResidencyRegion) {
}
