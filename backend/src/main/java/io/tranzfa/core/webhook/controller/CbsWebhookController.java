package io.tranzfa.core.webhook.controller;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import io.tranzfa.core.common.dto.ApiResponse;
import io.tranzfa.core.webhook.service.CbsWebhookService;
import lombok.RequiredArgsConstructor;
import org.apache.commons.lang3.StringUtils;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

@RestController
@RequestMapping("/api/v1/webhooks/cbs")
@RequiredArgsConstructor
@Tag(name = "CBS Webhooks", description = "HMAC-SHA256 verified callbacks from Oreban Core Banking System")
public class CbsWebhookController {

    private final CbsWebhookService cbsWebhookService;

    @PostMapping
    @Operation(summary = "Receive signed default Oreban CBS webhook event")
    public ResponseEntity<ApiResponse<Map<String, String>>> receiveDefaultWebhook(
            @RequestBody String rawPayload,
            @RequestHeader(value = "X-Oreban-Signature", required = false) String orebanSig,
            @RequestHeader(value = "X-Tranzfa-Signature", required = false) String tranzfaSig,
            @RequestHeader(value = "X-Webhook-Signature", required = false) String genericSig) {
        return handle("oreban", rawPayload, firstNonBlank(orebanSig, tranzfaSig, genericSig));
    }

    @PostMapping("/{provider}")
    @Operation(summary = "Receive signed CBS webhook event for a specific provider")
    public ResponseEntity<ApiResponse<Map<String, String>>> receiveProviderWebhook(
            @PathVariable String provider,
            @RequestBody String rawPayload,
            @RequestHeader(value = "X-Oreban-Signature", required = false) String orebanSig,
            @RequestHeader(value = "X-Tranzfa-Signature", required = false) String tranzfaSig,
            @RequestHeader(value = "X-Webhook-Signature", required = false) String genericSig) {
        return handle(provider, rawPayload, firstNonBlank(orebanSig, tranzfaSig, genericSig));
    }

    private ResponseEntity<ApiResponse<Map<String, String>>> handle(String provider, String rawPayload, String signature) {
        String outcome = cbsWebhookService.handleWebhook(provider, rawPayload, signature);
        return ResponseEntity.ok(ApiResponse.success("Webhook processed", Map.of("outcome", outcome)));
    }

    private String firstNonBlank(String... values) {
        for (String v : values) {
            if (StringUtils.isNotBlank(v)) return v;
        }
        return null;
    }
}
