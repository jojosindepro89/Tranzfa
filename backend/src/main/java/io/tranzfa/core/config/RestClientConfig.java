package io.tranzfa.core.config;

import org.apache.commons.lang3.StringUtils;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.web.client.RestClient;

import java.time.Duration;

@Configuration
public class RestClientConfig {

    private final OrebanProperties orebanProperties;
    private final SmsProperties smsProperties;
    private final VtuProperties vtuProperties;

    public RestClientConfig(
            OrebanProperties orebanProperties,
            SmsProperties smsProperties,
            VtuProperties vtuProperties) {
        this.orebanProperties = orebanProperties;
        this.smsProperties = smsProperties;
        this.vtuProperties = vtuProperties;
    }

    @Bean
    public RestClient openAiRestClient() {
        return buildClient("https://api.openai.com/v1", 10, 45);
    }

    @Bean
    public RestClient orebanRestClient() {
        int connectSecs = Math.max(2, orebanProperties.connectTimeoutSeconds());
        int readSecs = Math.max(5, orebanProperties.readTimeoutSeconds());
        String baseUrl = StringUtils.isNotBlank(orebanProperties.baseUrl())
                ? orebanProperties.baseUrl().trim()
                : "https://unconfigured.oreban.invalid";
        return buildClient(baseUrl, connectSecs, readSecs);
    }

    @Bean
    public RestClient termiiSmsRestClient() {
        String baseUrl = StringUtils.isNotBlank(smsProperties.baseUrl())
                ? smsProperties.baseUrl().trim()
                : "https://v3.api.termii.com";
        return buildClient(baseUrl, 10, 15);
    }

    @Bean
    public RestClient vtuRestClient() {
        String configuredBase = StringUtils.isNotBlank(vtuProperties.baseUrl())
                ? vtuProperties.baseUrl().trim().replaceAll("/+$", "")
                : "";
        String secret = StringUtils.defaultString(vtuProperties.secretKey()).trim();
        String baseUrl;
        if (StringUtils.isBlank(configuredBase)) {
            baseUrl = secret.startsWith("vtu_sk_live_")
                    ? "https://api.vtu.ng/v1"
                    : "https://sandbox.vtu.ng/v1";
        } else if (secret.startsWith("vtu_sk_test_") && configuredBase.contains("api.vtu.ng")) {
            baseUrl = "https://sandbox.vtu.ng/v1";
        } else if (secret.startsWith("vtu_sk_live_") && configuredBase.contains("sandbox.vtu.ng")) {
            baseUrl = "https://api.vtu.ng/v1";
        } else {
            baseUrl = configuredBase;
        }
        return buildClient(baseUrl, 10, 25);
    }

    private RestClient buildClient(String baseUrl, int connectSeconds, int readSeconds) {
        SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(Duration.ofSeconds(connectSeconds));
        factory.setReadTimeout(Duration.ofSeconds(readSeconds));
        return RestClient.builder()
                .baseUrl(baseUrl)
                .requestFactory(factory)
                .defaultHeader("Accept", "application/json")
                .defaultHeader("Content-Type", "application/json")
                .build();
    }
}
