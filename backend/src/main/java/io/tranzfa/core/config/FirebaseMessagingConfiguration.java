package io.tranzfa.core.config;

import com.google.auth.oauth2.GoogleCredentials;
import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import com.google.firebase.messaging.FirebaseMessaging;
import org.apache.commons.lang3.StringUtils;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Base64;

@Configuration
@ConditionalOnProperty(prefix = "app.push", name = "enabled", havingValue = "true")
public class FirebaseMessagingConfiguration {
    @Bean
    FirebaseApp firebaseApp(
            @Value("${app.push.project-id:}") String projectId,
            @Value("${app.push.credentials-json:}") String credentialsJson) throws IOException {
        if (projectId == null || projectId.isBlank()) {
            throw new IllegalStateException("app.push.project-id is required when push delivery is enabled.");
        }
        if (!FirebaseApp.getApps().isEmpty()) {
            return FirebaseApp.getInstance();
        }
        GoogleCredentials credentials = resolveCredentials(credentialsJson);
        FirebaseOptions options = FirebaseOptions.builder()
                .setCredentials(credentials)
                .setProjectId(projectId)
                .build();
        return FirebaseApp.initializeApp(options);
    }

    @Bean
    FirebaseMessaging firebaseMessaging(FirebaseApp firebaseApp) {
        return FirebaseMessaging.getInstance(firebaseApp);
    }

    private GoogleCredentials resolveCredentials(String rawCredentials) throws IOException {
        if (StringUtils.isBlank(rawCredentials)) {
            return GoogleCredentials.getApplicationDefault();
        }
        String trimmed = rawCredentials.trim();
        byte[] jsonBytes;
        if (trimmed.startsWith("{")) {
            jsonBytes = trimmed.getBytes(StandardCharsets.UTF_8);
        } else {
            jsonBytes = Base64.getDecoder().decode(trimmed);
        }
        try (var stream = new ByteArrayInputStream(jsonBytes)) {
            return GoogleCredentials.fromStream(stream);
        }
    }
}
