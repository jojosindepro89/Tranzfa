package io.tranzfa.core.auth.controller;

import io.tranzfa.core.auth.dto.CustomerNotificationResponse;
import io.tranzfa.core.auth.model.entity.Identity;
import io.tranzfa.core.auth.service.CustomerNotificationService;
import io.tranzfa.core.common.util.SecurityUtil;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/v1/notifications")
@RequiredArgsConstructor
public class CustomerNotificationController {
    private final CustomerNotificationService service;
    private final SecurityUtil securityUtil;

    @GetMapping
    public List<CustomerNotificationResponse> list() {
        Identity identity = securityUtil.getAuthenticatedIdentity();
        return service.list(identity.getId());
    }

    @PatchMapping("/{id}/read")
    public ResponseEntity<Void> markRead(@PathVariable Long id) {
        Identity identity = securityUtil.getAuthenticatedIdentity();
        service.markRead(identity.getId(), id);
        return ResponseEntity.noContent().build();
    }

    @PatchMapping("/read-all")
    public ResponseEntity<Map<String, Boolean>> markAllRead() {
        Identity identity = securityUtil.getAuthenticatedIdentity();
        service.markAllRead(identity.getId());
        return ResponseEntity.ok(Map.of("success", true));
    }
}
