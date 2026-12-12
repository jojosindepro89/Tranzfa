package io.tranzfa.core.config;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

@ConfigurationProperties(prefix = "app.cbs")
public record CbsProperties(
        @DefaultValue("oreban") String provider,
        @DefaultValue("true") boolean kycDelegatedToCbs,
        @DefaultValue("true") boolean accountOpeningDelegatedToCbs,
        @DefaultValue("false") boolean accountOpeningOnRegistration,
        @DefaultValue("true") boolean ledgerDelegatedToCbs) {
}
