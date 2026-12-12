package io.tranzfa.core.config;

import java.io.IOException;
import java.net.URI;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * Loads gitignored `.env.neon` when launching Spring Boot locally and normalizes
 * standard Neon `postgresql://` / `psql '...'` strings into JDBC format.
 */
public final class NeonEnvBootstrap {

    private NeonEnvBootstrap() {
    }

    public static void loadDefaultIfPresent() {
        List<Path> candidates = List.of(
                Path.of(".env.neon"),
                Path.of("backend", ".env.neon")
        );
        for (Path candidate : candidates) {
            if (Files.isRegularFile(candidate)) {
                loadFromFile(candidate);
                return;
            }
        }
        applyToSystemProperties(Map.of());
    }

    public static void loadFromFile(Path envFile) {
        if (envFile == null || !Files.isRegularFile(envFile)) {
            return;
        }
        try {
            Map<String, String> parsed = parseDotEnv(Files.readAllLines(envFile, StandardCharsets.UTF_8));
            applyToSystemProperties(parsed);
        } catch (IOException ignored) {
            // Leave normal Spring environment resolution intact if file cannot be read.
        }
    }

    static Map<String, String> parseDotEnv(List<String> lines) {
        Map<String, String> result = new LinkedHashMap<>();
        for (String rawLine : lines) {
            if (rawLine == null) continue;
            String line = rawLine.trim();
            if (line.isEmpty() || line.startsWith("#")) continue;
            if (line.startsWith("export ")) {
                line = line.substring("export ".length()).trim();
            }
            int eq = line.indexOf('=');
            if (eq <= 0) continue;
            String key = line.substring(0, eq).trim();
            String value = stripQuotes(line.substring(eq + 1).trim());
            if (!key.isEmpty() && !value.isEmpty() && !isPlaceholder(value)) {
                result.put(key, value);
            }
        }
        return result;
    }

    static void applyToSystemProperties(Map<String, String> rawVars) {
        Map<String, String> merged = new LinkedHashMap<>(rawVars);
        for (String key : List.of(
                "NEON_DATABASE_URL",
                "NEON_DATABASE_USER",
                "NEON_DATABASE_PASSWORD",
                "NEON_DIRECT_DATABASE_URL",
                "SPRING_DATASOURCE_URL",
                "SPRING_DATASOURCE_USERNAME",
                "SPRING_DATASOURCE_PASSWORD",
                "DATABASE_URL",
                "POSTGRES_URL",
                "DATABASE_URL_UNPOOLED",
                "POSTGRES_URL_NON_POOLING")) {
            String envVal = System.getenv(key);
            if (envVal != null && !envVal.isBlank() && !isPlaceholder(envVal)) {
                merged.put(key, envVal);
            }
        }
        if (isBlank(merged.get("NEON_DATABASE_URL"))) {
            String fallback = firstNonBlank(merged.get("DATABASE_URL"), merged.get("POSTGRES_URL"));
            if (fallback != null) {
                merged.put("NEON_DATABASE_URL", fallback);
            }
        }
        if (isBlank(merged.get("NEON_DIRECT_DATABASE_URL"))) {
            String directFallback = firstNonBlank(
                    merged.get("DATABASE_URL_UNPOOLED"),
                    merged.get("POSTGRES_URL_NON_POOLING"));
            if (directFallback != null) {
                merged.put("NEON_DIRECT_DATABASE_URL", directFallback);
            }
        }
        Map<String, String> normalized = normalizeDatabaseVars(merged);
        for (Map.Entry<String, String> entry : normalized.entrySet()) {
            String key = entry.getKey();
            String value = entry.getValue();
            if (value == null || value.isBlank()) continue;
            if (System.getProperty(key) != null) continue;
            String existingEnv = System.getenv(key);
            if (existingEnv == null || existingEnv.isBlank() || !value.equals(existingEnv)) {
                System.setProperty(key, value);
            }
        }
    }

    public static Map<String, String> normalizeDatabaseVars(Map<String, String> input) {
        Map<String, String> out = new LinkedHashMap<>(input);
        normalizeUrlKey(out, "NEON_DATABASE_URL", "NEON_DATABASE_USER", "NEON_DATABASE_PASSWORD");
        normalizeUrlKey(out, "SPRING_DATASOURCE_URL", "SPRING_DATASOURCE_USERNAME", "SPRING_DATASOURCE_PASSWORD");
        normalizeUrlKey(out, "NEON_DIRECT_DATABASE_URL", null, null);
        return out;
    }

    private static void normalizeUrlKey(
            Map<String, String> vars,
            String urlKey,
            String userKey,
            String passKey) {
        String raw = vars.get(urlKey);
        if (raw == null || raw.isBlank() || isPlaceholder(raw)) return;

        String cleaned = raw.trim();
        if (cleaned.startsWith("psql ")) {
            cleaned = stripQuotes(cleaned.substring(5).trim());
        } else {
            cleaned = stripQuotes(cleaned);
        }

        if (cleaned.startsWith("postgres://") || cleaned.startsWith("postgresql://")) {
            ParsedPgUri pg = parsePostgresUri(cleaned);
            if (pg != null) {
                vars.put(urlKey, pg.jdbcUrl());
                if (userKey != null && isBlank(vars.get(userKey)) && !isBlank(pg.username())) {
                    vars.put(userKey, pg.username());
                }
                if (passKey != null && isBlank(vars.get(passKey)) && !isBlank(pg.password())) {
                    vars.put(passKey, pg.password());
                }
            }
            return;
        }

        if (cleaned.startsWith("jdbc:postgresql://")) {
            vars.put(urlKey, stripChannelBinding(cleaned));
        }
    }

    private static ParsedPgUri parsePostgresUri(String rawUri) {
        try {
            String normalizedScheme = rawUri.startsWith("postgres://")
                    ? "postgresql://" + rawUri.substring("postgres://".length())
                    : rawUri;
            URI uri = URI.create(normalizedScheme);
            if (isBlank(uri.getHost())) return null;

            String username = null;
            String password = null;
            String userInfo = uri.getRawUserInfo();
            if (!isBlank(userInfo)) {
                int colon = userInfo.indexOf(':');
                if (colon >= 0) {
                    username = decodeComponent(userInfo.substring(0, colon));
                    password = decodeComponent(userInfo.substring(colon + 1));
                } else {
                    username = decodeComponent(userInfo);
                }
            }

            StringBuilder jdbc = new StringBuilder("jdbc:postgresql://").append(uri.getHost());
            if (uri.getPort() > 0) {
                jdbc.append(':').append(uri.getPort());
            }
            String path = uri.getRawPath();
            jdbc.append(isBlank(path) ? "/neondb" : path);

            String query = filterQuery(uri.getRawQuery());
            if (query.isEmpty()) {
                jdbc.append("?sslmode=require");
            } else {
                jdbc.append('?').append(query);
                if (!query.contains("sslmode=")) {
                    jdbc.append("&sslmode=require");
                }
            }

            return new ParsedPgUri(jdbc.toString(), username, password);
        } catch (IllegalArgumentException ex) {
            return null;
        }
    }

    private static String stripChannelBinding(String jdbcUrl) {
        int q = jdbcUrl.indexOf('?');
        if (q < 0) return jdbcUrl;
        String base = jdbcUrl.substring(0, q);
        String query = filterQuery(jdbcUrl.substring(q + 1));
        return query.isEmpty() ? base : base + "?" + query;
    }

    private static String filterQuery(String rawQuery) {
        if (isBlank(rawQuery)) return "";
        List<String> kept = new ArrayList<>();
        for (String param : rawQuery.split("&")) {
            if (param.isEmpty()) continue;
            String lower = param.toLowerCase();
            if (lower.startsWith("channel_binding=")) continue;
            kept.add(param);
        }
        return String.join("&", kept);
    }

    private static String decodeComponent(String value) {
        return URLDecoder.decode(value, StandardCharsets.UTF_8);
    }

    private static String stripQuotes(String value) {
        if (value.length() >= 2 && ((value.startsWith("\"") && value.endsWith("\""))
                || (value.startsWith("'") && value.endsWith("'")))) {
            return value.substring(1, value.length() - 1).trim();
        }
        return value;
    }

    private static boolean isPlaceholder(String value) {
        return value.contains("replace-with-") || value.contains("ep-your-project");
    }

    private static boolean isBlank(String value) {
        return value == null || value.isBlank();
    }

    private static String firstNonBlank(String... values) {
        for (String value : values) {
            if (!isBlank(value)) {
                return value;
            }
        }
        return null;
    }

    private record ParsedPgUri(String jdbcUrl, String username, String password) {
    }
}
