package io.tranzfa.core.config;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Map;

import static org.assertj.core.api.Assertions.assertThat;

class NeonEnvBootstrapTest {

    @Test
    @DisplayName("Converts Neon psql/postgresql URI to JDBC URL and extracts credentials")
    void convertsPsqlAndPostgresqlUriToJdbc() {
        Map<String, String> parsed = NeonEnvBootstrap.parseDotEnv(List.of(
                "# comment",
                "SPRING_PROFILES_ACTIVE=neon",
                "NEON_DATABASE_URL=\"psql 'postgresql://neondb_owner:secret%40123@ep-cool-rain-12345.eu-central-1.aws.neon.tech/neondb?sslmode=require&channel_binding=require'\"",
                "NEON_DATABASE_USER=",
                "NEON_DATABASE_PASSWORD=",
                "JWT_SECRET=real-secret-value-at-least-32-characters-long"
        ));

        Map<String, String> normalized = NeonEnvBootstrap.normalizeDatabaseVars(parsed);

        assertThat(normalized.get("NEON_DATABASE_URL"))
                .isEqualTo("jdbc:postgresql://ep-cool-rain-12345.eu-central-1.aws.neon.tech/neondb?sslmode=require");
        assertThat(normalized.get("NEON_DATABASE_USER")).isEqualTo("neondb_owner");
        assertThat(normalized.get("NEON_DATABASE_PASSWORD")).isEqualTo("secret@123");
    }

    @Test
    @DisplayName("Preserves explicit user and password alongside JDBC URL while stripping channel_binding")
    void stripsChannelBindingFromJdbcUrl() {
        Map<String, String> normalized = NeonEnvBootstrap.normalizeDatabaseVars(Map.of(
                "NEON_DATABASE_URL", "jdbc:postgresql://ep-test.aws.neon.tech/neondb?sslmode=require&channel_binding=require",
                "NEON_DATABASE_USER", "explicit_user",
                "NEON_DATABASE_PASSWORD", "explicit_pass"
        ));

        assertThat(normalized.get("NEON_DATABASE_URL"))
                .isEqualTo("jdbc:postgresql://ep-test.aws.neon.tech/neondb?sslmode=require");
        assertThat(normalized.get("NEON_DATABASE_USER")).isEqualTo("explicit_user");
        assertThat(normalized.get("NEON_DATABASE_PASSWORD")).isEqualTo("explicit_pass");
    }

    @Test
    @DisplayName("Converts postgres:// scheme URL and preserves unpooled direct URL")
    void convertsPostgresSchemeAndDirectUrl() {
        Map<String, String> normalized = NeonEnvBootstrap.normalizeDatabaseVars(new java.util.LinkedHashMap<>(Map.of(
                "NEON_DATABASE_URL", "postgres://user_one:pass_one@ep-pooler.aws.neon.tech/neondb?sslmode=require",
                "NEON_DIRECT_DATABASE_URL", "postgresql://user_one:pass_one@ep-direct.aws.neon.tech/neondb?sslmode=require&channel_binding=require"
        )));

        assertThat(normalized.get("NEON_DATABASE_URL"))
                .isEqualTo("jdbc:postgresql://ep-pooler.aws.neon.tech/neondb?sslmode=require");
        assertThat(normalized.get("NEON_DATABASE_USER")).isEqualTo("user_one");
        assertThat(normalized.get("NEON_DATABASE_PASSWORD")).isEqualTo("pass_one");
        assertThat(normalized.get("NEON_DIRECT_DATABASE_URL"))
                .isEqualTo("jdbc:postgresql://ep-direct.aws.neon.tech/neondb?sslmode=require");
    }
}
