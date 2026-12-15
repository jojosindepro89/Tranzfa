package io.tranzfa.core.config;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.TestPropertySource;

import static org.assertj.core.api.Assertions.assertThat;

@SpringBootTest(classes = AppPropertiesBindingTest.TestConfig.class)
@TestPropertySource(properties = {
        "app.security.max-failed-attempts=3",
        "app.security.lock-duration-minutes=15",
        "app.security.pin-history-size=3",
        "app.security.password-history-size=5",
        "app.totp.digits=6",
        "app.totp.period-seconds=300",
        "app.totp.algorithm=SHA1",
        "app.otp.expiry-minutes=5",
        "app.otp.mock-mode=true",
        "app.jwt.secret=test-only-jwt-secret-for-unit-tests-2026-never-use-in-production",
        "app.jwt.access-token-expiration-ms=900000",
        "app.jwt.refresh-token-expiration-ms=604800000",
        "app.jwt.mobile-ttl=432000000",
        "app.jwt.web-ttl=86400000",
        "app.banking.tier1-daily-limit-ngn=50000.0",
        "app.banking.tier2-daily-limit-ngn=200000.0",
        "app.banking.tier3-daily-limit-ngn=10000000.0",
        "app.banking.interbank-transfer-fee-ngn=10.75",
        "app.banking.device-switch-cooldown-limit-ngn=20000.0",
        "app.banking.device-switch-cooldown-hours=24",
        "app.async.core-pool-size=4",
        "app.async.max-pool-size=10",
        "app.async.queue-capacity=50",
        "app.async.thread-name-prefix=TranzfaAsync-",
        "app.passkey.rp-id=tranzfa.io",
        "app.passkey.rp-name=Tranzfa Core Banking",
        "app.passkey.origins=https://tranzfa.io,https://app.tranzfa.io",
        "app.passkey.mock-mode=true",
        "app.passkey.timeout-seconds=300",
        "app.cbs.provider=oreban",
        "app.oreban.base-url=https://sandbox.oreban.ng",
        "app.oreban.api-key=ob_test_key",
        "app.banking.cbn.tier1-max-balance-ngn=300000.0",
        "app.banking.cbn.tier2-max-balance-ngn=500000.0",
        "app.sms.provider=termii",
        "app.sms.sender-id=Tranzfa",
        "app.vtu.provider=vtung",
        "app.vtu.base-url=https://sandbox.vtu.ng/v1",
        "app.collections.fee-ngn=100.0",
        "app.support.email=support@tranzfa.ng",
        "app.global.wire-fee-usd=2.50"
})
class AppPropertiesBindingTest {

    @EnableConfigurationProperties({
            AppProperties.class,
            CbsProperties.class,
            OrebanProperties.class,
            CbnComplianceProperties.class,
            SmsProperties.class,
            VtuProperties.class,
            CollectionsProperties.class,
            SupportProperties.class,
            GlobalProperties.class
    })
    static class TestConfig {
    }

    @Autowired
    private AppProperties appProperties;
    @Autowired
    private CbsProperties cbsProperties;
    @Autowired
    private OrebanProperties orebanProperties;
    @Autowired
    private CbnComplianceProperties cbnComplianceProperties;
    @Autowired
    private SmsProperties smsProperties;
    @Autowired
    private VtuProperties vtuProperties;
    @Autowired
    private CollectionsProperties collectionsProperties;
    @Autowired
    private SupportProperties supportProperties;
    @Autowired
    private GlobalProperties globalProperties;

    @Test
    @DisplayName("Should successfully bind AppProperties and CBN/Oreban integration records")
    void shouldBindAppPropertiesSuccessfully() {
        assertThat(appProperties).isNotNull();
        assertThat(appProperties.otp().mockMode()).isTrue();
        assertThat(appProperties.passkey().mockMode()).isTrue();
        assertThat(appProperties.passkey().rpId()).isEqualTo("tranzfa.io");
        assertThat(appProperties.banking().tier3DailyLimitNgn()).isEqualTo(10000000.0);
        assertThat(cbsProperties.provider()).isEqualTo("oreban");
        assertThat(cbsProperties.kycDelegatedToCbs()).isTrue();
        assertThat(orebanProperties.baseUrl()).isEqualTo("https://sandbox.oreban.ng");
        assertThat(cbnComplianceProperties.tier1MaxBalanceNgn()).isEqualTo(300000.0);
        assertThat(cbnComplianceProperties.tier2MaxBalanceNgn()).isEqualTo(500000.0);
        assertThat(smsProperties.provider()).isEqualTo("termii");
        assertThat(smsProperties.senderId()).isEqualTo("Tranzfa");
        assertThat(smsProperties.notificationsEnabled()).isFalse();
        assertThat(smsProperties.notificationTypes()).containsExactlyInAnyOrder("transaction", "security", "account");
        assertThat(vtuProperties.provider()).isEqualTo("vtung");
        assertThat(vtuProperties.baseUrl()).isEqualTo("https://sandbox.vtu.ng/v1");
        assertThat(collectionsProperties.feeNgn()).isEqualTo(100.0);
        assertThat(supportProperties.email()).isEqualTo("support@tranzfa.ng");
        assertThat(globalProperties.wireFeeUsd()).isEqualTo(2.50);
    }
}
