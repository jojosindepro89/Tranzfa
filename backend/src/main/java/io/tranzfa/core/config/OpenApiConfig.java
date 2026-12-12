package io.tranzfa.core.config;

import io.swagger.v3.oas.models.Components;
import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.info.Contact;
import io.swagger.v3.oas.models.info.Info;
import io.swagger.v3.oas.models.info.License;
import io.swagger.v3.oas.models.security.SecurityRequirement;
import io.swagger.v3.oas.models.security.SecurityScheme;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;


@Configuration
public class OpenApiConfig {

    private static final String BEARER_AUTH = "BearerAuth";
    private static final String BEARER_AUTHENTICATION = "BearerAuthentication";

    @Bean
    public OpenAPI customOpenAPI() {
        return new OpenAPI()
                .info(new Info()
                        .title("Tranzfa Backend API")
                        .version("1.0.0")
                        .description("Customer authentication, provider backed account provisioning, KYC review, notifications, and AI support endpoints. " +
                                "Payment initiation, settlement, ledger posting, reconciliation, cards, and bill payment are not enabled by this service.")
                        .contact(new Contact()
                                .name("Tranzfa Engineering Team")
                                .email("engineering@tranzfa.io")
                                .url("https://tranzfa.io"))
                        .license(new License()
                                .name("Proprietary")
                                .url("https://tranzfa.io/terms")))
                .addSecurityItem(new SecurityRequirement().addList(BEARER_AUTH))
                .components(new Components()
                        .addSecuritySchemes(BEARER_AUTH, new SecurityScheme()
                                .name(BEARER_AUTH)
                                .type(SecurityScheme.Type.HTTP)
                                .scheme("bearer")
                                .bearerFormat("JWT")
                                .description("Provide the JWT Bearer access token issued upon completing login or registration."))
                        .addSecuritySchemes(BEARER_AUTHENTICATION, new SecurityScheme()
                                .name(BEARER_AUTHENTICATION)
                                .type(SecurityScheme.Type.HTTP)
                                .scheme("bearer")
                                .bearerFormat("JWT")
                                .description("Provide the JWT Bearer access token issued upon completing login or registration.")));
    }
}
