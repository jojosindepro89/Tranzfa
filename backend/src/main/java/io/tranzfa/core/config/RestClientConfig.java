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
    private final PairgateProperties pairgateProperties;

    public RestClientConfig(
            OrebanProperties orebanProperties,
            SmsProperties smsProperties,
            PairgateProperties pairgateProperties) {
        this.orebanProperties = orebanProperties;
        this.smsProperties = smsProperties;
        this.pairgateProperties = pairgateProperties;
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
    public RestClient pairgateRestClient() {
        String baseUrl = StringUtils.isNotBlank(pairgateProperties.baseUrl())
                ? pairgateProperties.baseUrl().trim()
                : "https://pairgate.com/api/v1";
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
