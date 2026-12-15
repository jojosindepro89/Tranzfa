package io.tranzfa.core.auth.controller;

import com.google.firebase.messaging.FirebaseMessaging;
import io.tranzfa.core.auth.dto.PushTokenRequest;
import io.tranzfa.core.auth.model.entity.Identity;
import io.tranzfa.core.auth.model.entity.PushDeviceToken;
import io.tranzfa.core.auth.repository.PushDeviceTokenRepository;
import io.tranzfa.core.auth.repository.CustomerRepository;
import io.tranzfa.core.auth.service.CustomerNotificationService;
import io.tranzfa.core.common.util.SecurityUtil;
import io.tranzfa.core.common.exception.ConflictException;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import java.util.Map;

@RestController
@RequestMapping("/api/v1/notifications/devices")
@RequiredArgsConstructor
public class PushNotificationController {
    private final PushDeviceTokenRepository repository;
    private final CustomerRepository customerRepository;
    private final CustomerNotificationService customerNotificationService;
    private final ObjectProvider<FirebaseMessaging> firebaseMessaging;
    private final SecurityUtil securityUtil;

    @PostMapping
    public ResponseEntity<Void> register(@Valid @RequestBody PushTokenRequest request) {
        Identity identity = securityUtil.getAuthenticatedIdentity();
        PushDeviceToken device = repository.findByToken(request.getToken()).orElseGet(PushDeviceToken::new);
        if (device.getIdentity() != null && !device.getIdentity().getId().equals(identity.getId())) {
            throw new ConflictException("This push token is already registered to another account. Log out from that account on this device first.");
        }
        device.setIdentity(identity);
        device.setToken(request.getToken());
        device.setPlatform(request.getPlatform().toLowerCase());
        device.setDeviceId(request.getDeviceId());
        repository.save(device);
        return ResponseEntity.noContent().build();
    }

    @DeleteMapping
    public ResponseEntity<Void> unregister(@Valid @RequestBody PushTokenRequest request) {
        Identity identity = securityUtil.getAuthenticatedIdentity();
        repository.deleteByIdentity_IdAndToken(identity.getId(), request.getToken());
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/marketing-consent")
    public ResponseEntity<Map<String, Boolean>> getMarketingConsent() {
        return ResponseEntity.ok(Map.of("marketingOptIn", securityUtil.getAuthenticatedCustomer().isMarketingOptIn()));
    }

    @PatchMapping("/marketing-consent")
    public ResponseEntity<Void> updateMarketingConsent(@RequestBody Map<String, Boolean> request) {
        var customer = securityUtil.getAuthenticatedCustomer();
        customer.setMarketingOptIn(Boolean.TRUE.equals(request.get("marketingOptIn")));
        customerRepository.save(customer);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/status")
    public ResponseEntity<Map<String, Object>> getPushStatus() {
        Identity identity = securityUtil.getAuthenticatedIdentity();
        int registeredDevices = repository.findAllByIdentity_Id(identity.getId()).size();
        boolean fcmConfigured = firebaseMessaging.getIfAvailable() != null;
        return ResponseEntity.ok(Map.of(
                "pushDeliveryEnabled", fcmConfigured,
                "registeredDeviceCount", registeredDevices
        ));
    }

    @PostMapping("/test")
    public ResponseEntity<Map<String, Object>> sendTestNotification() {
        Identity identity = securityUtil.getAuthenticatedIdentity();
        var note = customerNotificationService.publish(
                identity,
                "Tranzfa Security Alert",
                "Push and in-app notification channel test verified.",
                "security");
        return ResponseEntity.ok(Map.of(
                "sent", true,
                "notificationId", note.id(),
                "pushDeliveryEnabled", firebaseMessaging.getIfAvailable() != null
        ));
    }
}
