package io.tranzfa.core.ai.controller;

import io.tranzfa.core.ai.dto.AiChatRequest;
import io.tranzfa.core.ai.dto.AiChatResponse;
import io.tranzfa.core.ai.dto.AiDataConsentRequest;
import io.tranzfa.core.ai.dto.AiDataConsentResponse;
import io.tranzfa.core.ai.dto.AiInsightResponse;
import io.tranzfa.core.ai.dto.AiInvoiceDraftRequest;
import io.tranzfa.core.ai.dto.AiInvoiceDraftResponse;
import io.tranzfa.core.ai.service.AiAssistantService;
import io.tranzfa.core.common.util.SecurityUtil;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.util.Map;

@RestController
@RequestMapping("/api/v1/ai")
@RequiredArgsConstructor
public class AiAssistantController {
    private final AiAssistantService service;
    private final SecurityUtil securityUtil;

    @PostMapping("/chat")
    public AiChatResponse chat(@Valid @RequestBody AiChatRequest request) {
        return service.chat(securityUtil.getAuthenticatedIdentity(), request);
    }

    @GetMapping("/data-consent")
    public AiDataConsentResponse getDataConsent() {
        return service.getConsent(securityUtil.getAuthenticatedIdentity());
    }

    @PutMapping("/data-consent")
    public AiDataConsentResponse setDataConsent(@RequestBody AiDataConsentRequest request) {
        return service.setConsent(securityUtil.getAuthenticatedIdentity(), request);
    }

    @GetMapping("/insights")
    public AiInsightResponse getInsights() {
        return service.insights(securityUtil.getAuthenticatedIdentity(), null);
    }

    @PostMapping("/insights")
    public AiInsightResponse generateInsights(@RequestBody(required = false) Map<String, Object> accountContext) {
        return service.insights(securityUtil.getAuthenticatedIdentity(), accountContext);
    }

    @PostMapping("/invoice-draft")
    public AiInvoiceDraftResponse draftInvoice(@Valid @RequestBody AiInvoiceDraftRequest request) {
        securityUtil.getAuthenticatedIdentity();
        return service.draftInvoice(request);
    }

    @PostMapping(value = "/transcribe", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public AiChatResponse transcribeVoiceNote(@RequestParam("file") MultipartFile file) throws IOException {
        securityUtil.getAuthenticatedIdentity();
        return service.transcribeAudio(
                file.getBytes(),
                file.getOriginalFilename(),
                file.getContentType()
        );
    }

    @PostMapping("/speak")
    public ResponseEntity<byte[]> speakReply(@RequestBody Map<String, String> payload) {
        securityUtil.getAuthenticatedIdentity();
        String text = payload != null ? payload.get("text") : "";
        byte[] audio = service.synthesizeSpeech(text);
        if (audio.length == 0) {
            return ResponseEntity.status(503).build();
        }
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType("audio/mpeg"))
                .body(audio);
    }
}
